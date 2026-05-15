import pytest

from apps.operations.cep_service import BrasilApiCepClient, CepInvalidError
from apps.operations.cnpj_service import OpenCnpjClient, CnpjInvalidError


def test_normalize_cep_accepts_formatted_input():
    assert BrasilApiCepClient.normalize_cep("71.990-000") == "71990000"


def test_normalize_cep_rejects_invalid_length():
    with pytest.raises(CepInvalidError):
        BrasilApiCepClient.normalize_cep("123")


def test_normalize_cnpj_accepts_formatted_input():
    assert OpenCnpjClient.normalize_cnpj("04.252.011/0001-10") == "04252011000110"


def test_normalize_cnpj_rejects_invalid_length():
    with pytest.raises(CnpjInvalidError):
        OpenCnpjClient.normalize_cnpj("123")
