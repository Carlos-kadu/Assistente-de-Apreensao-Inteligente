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
