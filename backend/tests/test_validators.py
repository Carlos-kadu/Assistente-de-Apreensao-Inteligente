import pytest
from rest_framework import serializers

from apps.operations.validators import only_digits, validate_cnpj, validate_cpf


def test_only_digits_removes_non_numeric_chars():
    assert only_digits('CPF: 529.982.247-25') == '52998224725'


def test_validate_cpf_accepts_valid_value():
    assert validate_cpf('529.982.247-25') == '52998224725'


def test_validate_cpf_rejects_repeated_digits():
    with pytest.raises(serializers.ValidationError):
        validate_cpf('111.111.111-11')


def test_validate_cnpj_accepts_valid_value():
    assert validate_cnpj('04.252.011/0001-10') == '04252011000110'


def test_validate_cnpj_rejects_invalid_length():
    with pytest.raises(serializers.ValidationError):
        validate_cnpj('12.345.678/0001')
