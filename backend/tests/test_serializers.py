from datetime import date

import pytest
from django.contrib.auth import get_user_model

from apps.operations.models import Operation, Suspect, SuspectType
from apps.operations.serializers import OperationSerializer, SuspectSerializer
from apps.users.serializers import UserCreateSerializer

User = get_user_model()


@pytest.mark.django_db
def test_operation_serializer_normalizes_cep_and_state():
    serializer = OperationSerializer(
        data={
            "name": "Operacao A",
            "date": date(2026, 1, 1),
            "cep": "71990000",
            "state": "df",
        }
    )

    assert serializer.is_valid(), serializer.errors
    assert serializer.validated_data["cep"] == "71990-000"
    assert serializer.validated_data["state"] == "DF"


@pytest.mark.django_db
def test_suspect_serializer_normalizes_document_and_address_fields():
    operation = Operation.objects.create(name="Operacao B", date=date(2026, 2, 2))

    serializer = SuspectSerializer(
        data={
            "operation": operation.id,
            "type": SuspectType.PERSON,
            "name": "Fulano",
            "cpf": "529.982.247-25",
            "cep": "71990000",
            "state": "df",
            "city": "  Brasilia  ",
        }
    )

    assert serializer.is_valid(), serializer.errors
    assert serializer.validated_data["cpf"] == "52998224725"
    assert serializer.validated_data["cep"] == "71990-000"
    assert serializer.validated_data["state"] == "DF"
    assert serializer.validated_data["city"] == "Brasilia"


@pytest.mark.django_db
def test_suspect_serializer_rejects_invalid_cpf():
    operation = Operation.objects.create(name="Operacao C", date=date(2026, 3, 3))

    serializer = SuspectSerializer(
        data={
            "operation": operation.id,
            "type": SuspectType.PERSON,
            "name": "Beltrano",
            "cpf": "11111111111",
        }
    )

    assert serializer.is_valid() is False
    assert "non_field_errors" in serializer.errors or "cpf" in serializer.errors


@pytest.mark.django_db
def test_suspect_model_str_returns_name():
    operation = Operation.objects.create(name="Operacao D", date=date(2026, 4, 4))
    suspect = Suspect.objects.create(operation=operation, type=SuspectType.PERSON, name="Ciclano")

    assert str(suspect) == "Ciclano"


@pytest.mark.django_db
def test_user_create_serializer_hashes_password():
    serializer = UserCreateSerializer(
        data={
            "username": "novo_usuario",
            "first_name": "Novo",
            "last_name": "Usuario",
            "email": "novo@exemplo.com",
            "registration_number": "12345",
            "password": "senha-segura-123",
            "role": "agente",
            "is_admin": False,
        }
    )

    assert serializer.is_valid(), serializer.errors
    user = serializer.save()

    assert user.password != "senha-segura-123"
    assert user.check_password("senha-segura-123")


@pytest.mark.django_db
def test_operation_serializer_rejects_update_when_operation_is_closed():
    operation = Operation.objects.create(
        name="Operacao Fechada",
        date=date(2026, 5, 1),
        is_closed=True,
    )
    serializer = OperationSerializer(
        instance=operation,
        data={"name": "Novo Nome", "date": operation.date},
        partial=True,
    )

    assert serializer.is_valid() is False
    assert "non_field_errors" in serializer.errors
