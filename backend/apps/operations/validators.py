import re

from rest_framework import serializers


def only_digits(value: str | None) -> str:
    return re.sub(r"\D", "", value or "")


def validate_cpf(value: str) -> str:
    cpf = only_digits(value)

    if len(cpf) != 11:
        raise serializers.ValidationError("CPF deve conter exatamente 11 digitos.")

    if cpf == cpf[0] * 11:
        raise serializers.ValidationError("CPF invalido.")

    def _digit(base: str, weight_start: int) -> int:
        total = sum(int(number) * weight for number, weight in zip(base, range(weight_start, 1, -1)))
        remainder = total % 11
        return 0 if remainder < 2 else 11 - remainder

    first_digit = _digit(cpf[:9], 10)
    second_digit = _digit(cpf[:9] + str(first_digit), 11)

    if cpf[-2:] != f"{first_digit}{second_digit}":
        raise serializers.ValidationError("CPF invalido.")

    return cpf


def validate_cnpj(value: str) -> str:
    cnpj = only_digits(value)

    if len(cnpj) != 14:
        raise serializers.ValidationError("CNPJ deve conter exatamente 14 digitos.")

    if cnpj == cnpj[0] * 14:
        raise serializers.ValidationError("CNPJ invalido.")

    def _digit(base: str, weights: list[int]) -> int:
        total = sum(int(number) * weight for number, weight in zip(base, weights))
        remainder = total % 11
        return 0 if remainder < 2 else 11 - remainder

    first_weights = [5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2]
    second_weights = [6, 5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2]
    first_digit = _digit(cnpj[:12], first_weights)
    second_digit = _digit(cnpj[:12] + str(first_digit), second_weights)

    if cnpj[-2:] != f"{first_digit}{second_digit}":
        raise serializers.ValidationError("CNPJ invalido.")

    return cnpj
