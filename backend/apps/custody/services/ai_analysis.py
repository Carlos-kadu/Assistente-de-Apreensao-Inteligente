import base64
import asyncio
import inspect
import json
import logging
import re
import time
from io import BytesIO

from django.conf import settings
from google import genai
from google.genai import types
from openai import AsyncOpenAI
from PIL import Image

logger = logging.getLogger(__name__)


class AIAnalysisService:
    def __init__(self):
        self.provider = getattr(settings, "AI_PROVIDER", "gemini")
        self.google_api_key = getattr(settings, "GOOGLE_API_KEY", None)
        self.gemini_model_name = getattr(settings, "GOOGLE_AI_MODEL", "gemini-2.0-flash-lite")
        self.gemini_max_attempts = int(getattr(settings, "GOOGLE_AI_MAX_ATTEMPTS", 3))
        self.gemini_retry_delay_seconds = float(getattr(settings, "GOOGLE_AI_RETRY_DELAY_SECONDS", 1.0))
        self.ollama_host = getattr(settings, "OLLAMA_HOST", "http://ollama:11434").rstrip("/")
        self.ollama_model_name = getattr(settings, "OLLAMA_MODEL", "qwen3-vl:8b")
        self.ollama_timeout_seconds = float(getattr(settings, "OLLAMA_TIMEOUT_SECONDS", 180))
        self.ollama_reasoning_effort = getattr(settings, "OLLAMA_REASONING_EFFORT", "").strip()
        self.ollama_keep_alive = getattr(settings, "OLLAMA_KEEP_ALIVE", "").strip()
        self.image_max_width = int(getattr(settings, "AI_IMAGE_MAX_WIDTH", 800))
        self.image_max_height = int(getattr(settings, "AI_IMAGE_MAX_HEIGHT", 800))
        self.image_quality = int(getattr(settings, "AI_IMAGE_QUALITY", 75))

        if self.provider == "gemini":
            if self.google_api_key:
                logger.info(
                    "AIAnalysisService inicializado com provider=gemini | "
                    f"modelo={self.gemini_model_name}"
                )
            else:
                logger.warning("GOOGLE_API_KEY nao configurada no settings.")
        elif self.provider in {"ollama_cpu", "ollama_gpu"}:
            logger.info(
                f"AIAnalysisService inicializado com provider={self.provider} | "
                f"modelo={self.ollama_model_name} | host={self.ollama_host}"
            )
        else:
            logger.warning(
                f"AI_PROVIDER invalido: {self.provider}. "
                "Valores suportados: gemini, ollama_cpu, ollama_gpu."
            )

    def _build_ollama_client(self):
        return AsyncOpenAI(
            base_url=f"{self.ollama_host}/v1",
            api_key="ollama",
            timeout=self.ollama_timeout_seconds,
            max_retries=2,
        )

    async def _close_client_safely(self, client):
        if not client:
            return

        close_method = getattr(client, "close", None)
        if callable(close_method):
            try:
                close_result = close_method()
                if inspect.isawaitable(close_result):
                    await close_result
            except Exception:
                logger.debug("Falha ao fechar cliente async", exc_info=True)

        aio_client = getattr(client, "aio", None)
        aclose_method = getattr(aio_client, "aclose", None)
        if callable(aclose_method):
            try:
                await aclose_method()
            except Exception:
                logger.debug("Falha ao fechar cliente aio", exc_info=True)

    def _resize_image(self, img_file, max_width=None, max_height=None, quality=None):
        max_width = max_width or self.image_max_width
        max_height = max_height or self.image_max_height
        quality = quality or self.image_quality
        try:
            img_file.seek(0)
            img = Image.open(img_file)
            if img.mode != "RGB":
                img = img.convert("RGB")
            img.thumbnail((max_width, max_height), Image.Resampling.LANCZOS)
            output = BytesIO()
            img.save(output, format="JPEG", quality=quality)
            output.seek(0)
            return output.read()
        except Exception as e:
            logger.warning(f"Erro ao redimensionar imagem: {e}. Usando original.")
            img_file.seek(0)
            return img_file.read()

    def _is_overload_error(self, error):
        err_msg = str(error).upper()
        return "503" in err_msg or "UNAVAILABLE" in err_msg or "HIGH DEMAND" in err_msg

    def _normalize_result(self, raw_result):
        if isinstance(raw_result, list):
            merged_respostas = {}
            for obj in raw_result:
                if isinstance(obj, dict):
                    merged_respostas.update(obj.get("respostas", obj))
            result = {
                "respostas": merged_respostas,
                "followups": {},
                "identifier": "",
                "confidence_level": 5,
                "is_match": True,
            }
        else:
            result = raw_result

        if "respostas" not in result:
            result = {
                "respostas": result,
                "followups": {},
                "identifier": "",
                "confidence_level": 10,
                "is_match": True,
            }

        result.setdefault("followups", {})
        result.setdefault("identifier", "")
        result.setdefault("confidence_level", 10)
        result.setdefault("is_match", True)
        return result

    async def analyze_seizure_item(self, checklist_structure, image_files):
        if self.provider == "gemini" and not self.google_api_key:
            return {"error": "Servico de IA indisponivel (chave nao configurada)"}
        if self.provider not in {"gemini", "ollama_cpu", "ollama_gpu"}:
            return {"error": f"AI_PROVIDER invalido: {self.provider}"}
        if not image_files:
            return {"error": "Nenhuma imagem enviada para analise"}

        checklist_name = checklist_structure.get("name", "N/A")
        checklist_category = checklist_structure.get("category_name", "Geral")
        checklist_desc = checklist_structure.get("description", "")
        questions_schema = checklist_structure.get("estrutura_json", checklist_structure)
        questions_schema_json = json.dumps(
            questions_schema, ensure_ascii=False, separators=(",", ":")
        )

        system_instruction = (
            "Voce e um investigador forense especializado da PCDF. "
            "Sua missao e analisar imagens de itens apreendidos. "
            "REGRAS: "
            "1. Valide se o objeto na imagem corresponde ao checklist. Caso contrario, retorne strings vazias. "
            "2. Extraia APENAS dados tecnicos/fisicos visiveis. "
            "3. Retorne APENAS JSON valido, sem markdown e sem texto extra. "
            "4. Idioma: Portugues. "
            "5. Para campos de sim/nao, use estritamente 'sim' ou 'nao' (sem acento). "
            "6. Para campos de padrao de desenho ('pattern') deixe em branco."
        )

        prompt = f"""Analise a imagem para o checklist forense:
NOME: '{checklist_name}'
CATEGORIA: '{checklist_category}'
DESCRICAO: '{checklist_desc}'

Retorne exatamente este objeto JSON:
{{
  "respostas": {{ "pergunta_id": "valor" }},
  "followups": {{ "pai_id": {{ "filho_id": "valor" }} }},
  "identifier": "N de serie, IMEI ou Placa detectado",
  "confidence_level": 10,
  "is_match": true
}}

Regras:
1. Se a imagem NAO for compativel com o checklist, defina "is_match": false e campos vazios.
2. Extraia o identificador principal para "identifier".
3. Use os IDs deste esquema: {questions_schema_json}
"""

        gemini_contents = None
        ollama_content = None
        gemini_client = None
        ollama_client = None
        if self.provider == "gemini":
            gemini_contents = [prompt]
        else:
            ollama_content = [{"type": "text", "text": f"{system_instruction}\n\n{prompt}"}]

        try:
            for img_file in image_files:
                img_data = self._resize_image(img_file)
                if self.provider == "gemini":
                    gemini_contents.append(types.Part.from_bytes(data=img_data, mime_type="image/jpeg"))
                else:
                    b64_image = base64.b64encode(img_data).decode("utf-8")
                    ollama_content.append(
                        {"type": "image_url", "image_url": {"url": f"data:image/jpeg;base64,{b64_image}"}}
                    )
        except Exception as e:
            logger.error(f"Erro ao processar imagens: {e}")
            return {"error": str(e)}

        try:
            ai_start = time.time()
            if self.provider == "gemini":
                gemini_client = genai.Client(api_key=self.google_api_key)
                response = None
                max_attempts = max(1, self.gemini_max_attempts)
                for attempt in range(1, max_attempts + 1):
                    try:
                        response = await gemini_client.aio.models.generate_content(
                            model=self.gemini_model_name,
                            contents=gemini_contents,
                            config=types.GenerateContentConfig(
                                system_instruction=system_instruction,
                                response_mime_type="application/json",
                                temperature=0.1,
                            ),
                        )
                        break
                    except Exception as e:
                        if not self._is_overload_error(e) or attempt >= max_attempts:
                            raise

                        retry_delay = self.gemini_retry_delay_seconds * attempt
                        logger.warning(
                            "Gemini sobrecarregado (tentativa %s/%s). Nova tentativa em %.1fs.",
                            attempt,
                            max_attempts,
                            retry_delay,
                        )
                        await asyncio.sleep(retry_delay)

                text_response = (response.text or "").strip()
            else:
                ollama_kwargs = {
                    "model": self.ollama_model_name,
                    "messages": [{"role": "user", "content": ollama_content}],
                    "temperature": 0.1,
                    "timeout": self.ollama_timeout_seconds,
                }

                extra_body = {}
                if self.ollama_keep_alive:
                    extra_body["keep_alive"] = self.ollama_keep_alive
                if self.ollama_reasoning_effort:
                    extra_body["reasoning_effort"] = self.ollama_reasoning_effort
                if extra_body:
                    ollama_kwargs["extra_body"] = extra_body

                ollama_client = self._build_ollama_client()
                response = await ollama_client.chat.completions.create(**ollama_kwargs)
                text_response = (response.choices[0].message.content or "").strip()

            ai_duration = time.time() - ai_start
            logger.debug("IA raw response (inicio): %s", text_response[:1000])

            try:
                raw_result = json.loads(text_response)
            except json.JSONDecodeError:
                if "```" in text_response:
                    text_response = re.sub(r"```(?:json)?|```", "", text_response).strip()
                json_match = re.search(r"([\[\{].*[\]\}])", text_response, re.DOTALL)
                if json_match:
                    text_response = json_match.group(1)
                raw_result = json.loads(text_response)
            result = self._normalize_result(raw_result)

            logger.info(
                f"Analise concluida em {ai_duration:.2f}s | "
                f"Provider: {self.provider} | Match: {result.get('is_match')}"
            )
            return result
        except Exception as e:
            if self._is_overload_error(e):
                return {
                    "error": "IA_OVERLOAD",
                    "message": "O servico de IA esta com alta demanda. Tente novamente em alguns segundos.",
                }

            logger.error(f"Erro na IA: {e}", exc_info=True)
            return {"error": f"Erro na analise: {str(e)}"}
        finally:
            await self._close_client_safely(gemini_client)
            await self._close_client_safely(ollama_client)


_service_instance = None


def get_ai_service():
    global _service_instance
    if _service_instance is None:
        _service_instance = AIAnalysisService()
    return _service_instance
