import os
from typing import Any

import requests


class LLMProviderClient:
    def __init__(self) -> None:
        self.base_url = os.getenv("LLM_API_BASE_URL", "http://host.docker.internal:1234/v1")
        self.model = os.getenv("LLM_MODEL", "qwen2.5-7b-instruct")
        self.timeout_seconds = int(os.getenv("LLM_TIMEOUT_SECONDS", "30"))

    def suggest_narrative(self, payload: dict[str, Any]) -> tuple[str, str]:
        prompt = self._build_prompt(payload)
        endpoint = f"{self.base_url}/chat/completions"
        body = {
            "model": self.model,
            "temperature": 0.2,
            "messages": [
                {
                    "role": "system",
                    "content": (
                        "Voce e um assistente tecnico-juridico para autos de apreensao no Brasil. "
                        "Escreva descricao objetiva, sem suposicoes, com linguagem formal e tecnica."
                    ),
                },
                {"role": "user", "content": prompt},
            ],
        }

        response = requests.post(endpoint, json=body, timeout=self.timeout_seconds)
        response.raise_for_status()
        raw = response.text
        data = response.json()
        content = data["choices"][0]["message"]["content"].strip()
        return content, raw

    def _build_prompt(self, payload: dict[str, Any]) -> str:
        return (
            "Gere um paragrafo curto para Auto de Apresentacao e Apreensao com os seguintes dados: "
            f"categoria={payload.get('category', '')}; "
            f"marca={payload.get('brand', '')}; "
            f"modelo={payload.get('model_name', '')}; "
            f"numero_serie={payload.get('serial_number', '')}; "
            f"imei={payload.get('imei', '')}; "
            f"placa={payload.get('license_plate', '')}; "
            f"estado={payload.get('condition', '')}; "
            f"observacoes={payload.get('notes', '')}."
        )
