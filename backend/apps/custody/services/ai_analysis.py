import json
import logging
import google.generativeai as genai
from django.conf import settings
from PIL import Image
from io import BytesIO

logger = logging.getLogger(__name__)

class AIAnalysisService:
    def __init__(self):
        api_key = getattr(settings, "GOOGLE_API_KEY", None)
        model_name = getattr(settings, "GOOGLE_AI_MODEL",  None)

        if api_key:
            genai.configure(api_key=api_key)
            self.model = genai.GenerativeModel(model_name)
        else:
            self.model = None
            logger.warning("GOOGLE_API_KEY nao configurada no settings.")

    def analyze_seizure_item(self, checklist_structure, image_files):
        if not self.model:
            return {"error": "Servico de IA indisponivel (chave nao configurada)"}

        prompt = f"""
        Voce e um assistente pericial da Policia Civil do Distrito Federal (PCDF).
        Sua tarefa e analisar as fotos de um item apreendido e preencher o checklist fornecido.

        DIRETRIZES IMPORTANTES:
        1. NAO invente dados. Se nao conseguir identificar uma informacao com clareza nas fotos, deixe o valor como string vazia "".
        2. Preencha apenas os campos que descrevem o objeto (marca, modelo, cor, placa, numero de serie, danos, estado de conservacao, etc).
        3. Campos que dependem de acao humana (ex: onde foi encontrado, se foi colocado em modo aviao, testemunhas) devem ficar vazios "".
        4. O retorno DEVE ser um JSON valido seguindo estritamente a estrutura de RESPOSTAS definida abaixo.
        5. Forneca tambem um nivel de confianca de 0 a 10 para sua analise geral.

        EXEMPLO DE MAPEAMENTO:
        Se o checklist tiver uma pergunta de id "q_bloqueio" do tipo "yesno" que possui um followup de id "fq_senha":
        {{
            "respostas": {{ "q_bloqueio": "sim" }},
            "followups": {{ "q_bloqueio": {{ "fq_senha": "1234" }} }},
            "confidence_level": 10
        }}

        ESTRUTURA DO CHECKLIST (JSON):
        {json.dumps(checklist_structure, indent=2)}

        ESTRUTURA DE RESPOSTA ESPERADA (JSON):
        {{
            "respostas": {{
                "id_da_pergunta": "valor_detectado",
                ...
            }},
            "followups": {{
                "id_da_pergunta_pai": {{
                    "id_do_followup": "valor_detectado"
                }}
            }},
            "confidence_level": 8
        }}
        """

        images = []
        try:
            for img_file in image_files:
                img = Image.open(img_file)
                if img.mode in ("RGBA", "P"):
                    img = img.convert("RGB")
                images.append(img)
        except Exception as e:
            logger.error(f"Erro ao processar imagens para IA: {e}")
            return {"error": f"Erro ao processar imagens: {str(e)}"}

        if not images:
            return {"error": "Nenhuma imagem valida fornecida para analise."}

        try:
            response = self.model.generate_content([prompt] + images)

            text_response = response.text
            if "```json" in text_response:
                text_response = text_response.split("```json")[1].split("```")[0].strip()
            elif "```" in text_response:
                text_response = text_response.split("```")[1].split("```")[0].strip()

            return json.loads(text_response)
        except Exception as e:
            logger.error(f"Erro na geracao de conteudo pela IA: {e}")
            return {"error": f"Erro na analise da IA: {str(e)}"}
