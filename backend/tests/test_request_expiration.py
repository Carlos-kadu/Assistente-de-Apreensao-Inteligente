from datetime import date, timedelta

import pytest
from django.test import override_settings
from rest_framework.test import APIClient


@pytest.mark.django_db
@override_settings(REQUEST_EXPIRATION_DATE=None)
def test_requests_are_allowed_when_expiration_is_not_configured():
    client = APIClient()

    response = client.get("/api/health/")

    assert response.status_code == 200


@pytest.mark.django_db
@override_settings(REQUEST_EXPIRATION_DATE=date.today() - timedelta(days=1))
def test_requests_are_blocked_after_expiration_date():
    client = APIClient()

    response = client.get("/api/health/")

    assert response.status_code == 503
    assert "data limite atingida" in response.json()["detail"].lower()
