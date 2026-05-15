from datetime import date

import pytest
from django.contrib.auth import get_user_model
from rest_framework.test import APIClient

from apps.operations.models import Operation, Suspect, SuspectType

User = get_user_model()


@pytest.mark.django_db
def test_health_endpoint_is_public_and_returns_ok():
    client = APIClient()

    response = client.get("/api/health/")

    assert response.status_code == 200
    assert response.json()["status"] == "ok"


@pytest.mark.django_db
def test_stats_endpoint_requires_authentication():
    client = APIClient()

    response = client.get("/api/health/stats/")

    assert response.status_code == 401


@pytest.mark.django_db
def test_stats_endpoint_returns_counters_for_authenticated_user():
    user = User.objects.create_user(username="agente", password="senha-segura")
    operation = Operation.objects.create(name="Operacao E", date=date(2026, 5, 5))
    Suspect.objects.create(operation=operation, type=SuspectType.PERSON, name="Alvo X")

    client = APIClient()
    client.force_authenticate(user=user)

    response = client.get("/api/health/stats/")

    assert response.status_code == 200
    payload = response.json()
    assert payload["operations_count"] >= 1
    assert payload["suspects_count"] >= 1
