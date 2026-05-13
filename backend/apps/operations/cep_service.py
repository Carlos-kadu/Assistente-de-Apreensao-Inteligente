import re
from dataclasses import dataclass

import requests
from requests import RequestException


class CepLookupError(Exception):
    pass


class CepInvalidError(CepLookupError):
    pass


class CepNotFoundError(CepLookupError):
    pass


class CepServiceUnavailableError(CepLookupError):
    pass


@dataclass
class CepLookupResult:
    cep: str
    state: str
    city: str
    neighborhood: str
    street: str
    latitude: str | None = None
    longitude: str | None = None


class BrasilApiCepClient:
    BASE_URL = "https://brasilapi.com.br/api/cep/v2"

    @staticmethod
    def normalize_cep(cep: str) -> str:
        normalized = re.sub(r"\D", "", cep or "")
        if len(normalized) != 8:
            raise CepInvalidError("CEP deve conter exatamente 8 digitos.")
        return normalized

    def lookup(self, cep: str, timeout: float = 4.0) -> CepLookupResult:
        normalized_cep = self.normalize_cep(cep)

        try:
            response = requests.get(
                f"{self.BASE_URL}/{normalized_cep}",
                timeout=timeout,
            )
        except requests.Timeout as exc:
            raise CepServiceUnavailableError("Servico de CEP indisponivel no momento. Tente novamente.") from exc
        except RequestException as exc:
            raise CepServiceUnavailableError("Falha ao consultar servico de CEP. Tente novamente.") from exc

        if response.status_code == 404:
            raise CepNotFoundError("CEP nao encontrado.")

        if response.status_code >= 500:
            raise CepServiceUnavailableError("Servico de CEP indisponivel no momento. Tente novamente.")

        if response.status_code >= 400:
            raise CepInvalidError("CEP invalido.")

        payload = response.json()

        location = payload.get("location") or {}
        coordinates = location.get("coordinates") or {}

        return CepLookupResult(
            cep=payload.get("cep", normalized_cep),
            state=(payload.get("state") or "").upper(),
            city=payload.get("city") or "",
            neighborhood=payload.get("neighborhood") or "",
            street=payload.get("street") or "",
            latitude=coordinates.get("latitude"),
            longitude=coordinates.get("longitude"),
        )
