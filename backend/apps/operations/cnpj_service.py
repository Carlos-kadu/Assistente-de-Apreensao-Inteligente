from dataclasses import dataclass

import requests
from requests import RequestException

from apps.operations.validators import only_digits


class CnpjLookupError(Exception):
    pass


class CnpjInvalidError(CnpjLookupError):
    pass


class CnpjNotFoundError(CnpjLookupError):
    pass


class CnpjServiceUnavailableError(CnpjLookupError):
    pass


@dataclass
class CnpjLookupResult:
    cnpj: str
    razao_social: str
    nome_fantasia: str
    situacao_cadastral: str
    data_abertura: str | None
    porte: str
    capital_social: str
    cnae_fiscal_descricao: str
    address: dict
    socios: list[dict]


class OpenCnpjClient:
    BASE_URL = "https://api.opencnpj.org"

    @staticmethod
    def normalize_cnpj(cnpj: str) -> str:
        normalized = only_digits(cnpj)
        if len(normalized) != 14:
            raise CnpjInvalidError("CNPJ deve conter exatamente 14 digitos.")
        return normalized

    def lookup(self, cnpj: str, timeout: float = 6.0) -> CnpjLookupResult:
        normalized_cnpj = self.normalize_cnpj(cnpj)

        try:
            response = requests.get(
                f"{self.BASE_URL}/{normalized_cnpj}",
                timeout=timeout,
            )
        except requests.Timeout as exc:
            raise CnpjServiceUnavailableError("Servico de CNPJ indisponivel no momento. Tente novamente.") from exc
        except RequestException as exc:
            raise CnpjServiceUnavailableError("Falha ao consultar servico de CNPJ. Tente novamente.") from exc

        if response.status_code == 404:
            raise CnpjNotFoundError("CNPJ nao encontrado.")
        if response.status_code >= 500:
            raise CnpjServiceUnavailableError("Servico de CNPJ indisponivel no momento. Tente novamente.")
        if response.status_code >= 400:
            raise CnpjInvalidError("CNPJ invalido.")

        payload = response.json()
        socios_payload = payload.get("socios") or payload.get("QSA") or []
        socios = [
            {
                "nome": socio.get("nome_socio") or socio.get("nome") or "",
                "qualificacao": socio.get("qualificacao_socio") or socio.get("qualificacao") or "",
            }
            for socio in socios_payload
        ]

        return CnpjLookupResult(
            cnpj=only_digits(payload.get("cnpj", normalized_cnpj)),
            razao_social=payload.get("razao_social") or "",
            nome_fantasia=payload.get("nome_fantasia") or "",
            situacao_cadastral=payload.get("situacao_cadastral") or "",
            data_abertura=payload.get("data_abertura") or payload.get("data_inicio_atividade"),
            porte=payload.get("porte") or payload.get("porte_empresa") or "",
            capital_social=str(payload.get("capital_social") or ""),
            cnae_fiscal_descricao=payload.get("cnae_fiscal_descricao") or payload.get("cnae_principal") or "",
            address={
                "tipo_logradouro": payload.get("tipo_logradouro") or "",
                "logradouro": payload.get("logradouro") or "",
                "numero": payload.get("numero") or "",
                "complemento": payload.get("complemento") or "",
                "bairro": payload.get("bairro") or "",
                "municipio": payload.get("municipio") or "",
                "uf": payload.get("uf") or "",
                "cep": only_digits(payload.get("cep") or ""),
            },
            socios=socios,
        )
