import json
import logging
import time
import re
from django.conf import settings
from PIL import Image
from io import BytesIO
from google import genai
from google.genai import types

logger = logging.getLogger(__name__)

class AIAnalysisService:
    def __init__(self):
        api_key = getattr(settings, "GOOGLE_API_KEY", None)
        # Usando o modelo flash-lite como sugerido para performance
        self.model_name = getattr(settings, "GOOGLE_AI_MODEL", "gemini-2.0-flash-lite")

        if api_key:
            self.client = genai.Client(api_key=api_key)
            logger.info(f"AIAnalysisService inicializado com o modelo: {self.model_name} (SDK google-genai)")
        else:
            self.client = None
            logger.warning("GOOGLE_API_KEY nao configurada no settings.")

    def _resize_image(self, img_file, max_width=800, max_height=800):
        """Redimensiona imagem para reduzir tempo de processamento (800x800, quality 75)."""
        try:
            img = Image.open(img_file)
            img.thumbnail((max_width, max_height), Image.Resampling.LANCZOS)
            output = BytesIO()
            # Otimização de qualidade conforme item 3
            img.save(output, format='JPEG', quality=75)
            output.seek(0)
            return output.read()
        except Exception as e:
            logger.warning(f"Erro ao redimensionar imagem: {e}. Usando original.")
            return img_file.read()

    async def analyze_seizure_item(self, checklist_structure, image_files):
        if not self.client:
            return {"error": "Servico de IA indisponivel (chave nao configurada)"}

        checklist_name = checklist_structure.get('name', 'N/A')
        checklist_category = checklist_structure.get('category_name', 'Geral')
        checklist_desc = checklist_structure.get('description', '')

        # O esquema de perguntas real está aninhado ou na raiz dependendo de como o front envia
        questions_schema = checklist_structure.get('estrutura_json', checklist_structure)

        # System Instruction em PT-BR conforme item 6
        system_instruction = (
            "Você é um investigador forense especializado da PCDF. "
            "Sua missão é analisar imagens de itens apreendidos. "
            "REGRAS: "
            "1. Valide se o objeto na imagem corresponde ao checklist. Caso contrário, retorne strings vazias. "
            "2. Extraia APENAS dados técnicos/físicos visíveis. "
            "3. Retorne APENAS o JSON puro, sem explicações. "
            "4. Idioma: Português. "
            "5. Para campos de sim/não, use estritamente 'sim' ou 'nao' (sem acento). "
            "6. Para campos de padrão de desenho ('pattern') deixe em branco."
        )

        prompt = f"""Analise a imagem para o checklist forense:
NOME: '{checklist_name}'
CATEGORIA: '{checklist_category}'
DESCRIÇÃO: '{checklist_desc}'

Deve retornar exatamente este objeto JSON:
{{
  "respostas": {{ "pergunta_id": "valor" }},
  "followups": {{ "pai_id": {{ "filho_id": "valor" }} }},
  "identifier": "Nº de série, IMEI ou Placa detectado",
  "confidence_level": 10,
  "is_match": true
}}

Regras:
1. Se a imagem NÃO for compatível com o checklist (Nome, categoria ou descrição), defina "is_match": false e campos vazios.
2. Extraia o IDENTIFICADOR principal do objeto (IMEI para celulares, Placa para carros, Número de série para armas e eletrônicos) e coloque na chave "identifier".
3. Use estritamente os IDs deste esquema de perguntas: {json.dumps(questions_schema)}
"""

        logger.info(f"--- [IA PROMPT] ---\nSYSTEM: {system_instruction}\nUSER: {prompt}\n------------------")

        contents = [prompt]
        try:
            for img_file in image_files:
                img_data = self._resize_image(img_file)
                contents.append(types.Part.from_bytes(data=img_data, mime_type="image/jpeg"))
        except Exception as e:
            logger.error(f"Erro ao processar imagens: {e}")
            return {"error": str(e)}

        try:
            ai_start = time.time()
            # Chamada assíncrona usando o cliente aio do novo SDK
            response = await self.client.aio.models.generate_content(
                model=self.model_name,
                contents=contents,
                config=types.GenerateContentConfig(
                    system_instruction=system_instruction,
                    response_mime_type="application/json",
                    temperature=0.1,
                )
            )
            ai_duration = time.time() - ai_start

            text_response = response.text.strip()
            logger.info(f"--- [IA RESPONSE] ---\n{text_response}\n---------------------")

            # Limpeza de markdown se necessário
            if "```" in text_response:
                text_response = re.sub(r'```(?:json)?|```', '', text_response).strip()

            json_match = re.search(r'([\[\{].*[\]\}])', text_response, re.DOTALL)
            if json_match:
                text_response = json_match.group(1)
            
            raw_result = json.loads(text_response)

            # Contingência para múltiplos objetos (merge)
            if isinstance(raw_result, list):
                logger.info("IA retornou lista. Fazendo merge...")
                merged_respostas = {}
                for obj in raw_result:
                    if isinstance(obj, dict):
                        merged_respostas.update(obj.get("respostas", obj))
                result = {"respostas": merged_respostas, "followups": {}, "confidence_level": 5, "is_match": True}
            else:
                result = raw_result

            if "respostas" not in result:
                result = {"respostas": result, "followups": {}, "confidence_level": 10, "is_match": True}

            logger.info(f"Análise concluída em {ai_duration:.2f}s | Match: {result.get('is_match')}")
            return result
            
        except Exception as e:
            # Captura erros de alta demanda ou indisponibilidade
            err_msg = str(e).upper()
            if "503" in err_msg or "UNAVAILABLE" in err_msg or "HIGH DEMAND" in err_msg:
                return {"error": "IA_OVERLOAD", "message": "O serviço de IA está com alta demanda. Tente novamente em alguns segundos."}

            logger.error(f"Erro na IA: {e}", exc_info=True)
            return {"error": f"Erro na analise: {str(e)}"}

# Singleton conforme item 1
_service_instance = None

def get_ai_service():
    global _service_instance
    if _service_instance is None:
        _service_instance = AIAnalysisService()
    return _service_instance
