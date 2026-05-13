from unittest.mock import Mock, patch

from django.test import TestCase
from rest_framework.test import APIClient

from apps.users.models import User, UserRole


class CepLookupApiTests(TestCase):
    def setUp(self):
        self.client = APIClient()

    @patch("apps.operations.cep_service.requests.get")
    def test_lookup_cep_success(self, mock_get):
        mock_response = Mock()
        mock_response.status_code = 200
        mock_response.json.return_value = {
            "cep": "89010025",
            "state": "SC",
            "city": "Blumenau",
            "neighborhood": "Centro",
            "street": "Rua Doutor Luiz de Freitas Melro",
            "location": {
                "coordinates": {
                    "longitude": "-49.0629788",
                    "latitude": "-26.9244749",
                }
            },
        }
        mock_get.return_value = mock_response

        response = self.client.get("/api/operations/cep/89010-025/")

        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.data["cep"], "89010025")
        self.assertEqual(response.data["state"], "SC")
        self.assertEqual(response.data["city"], "Blumenau")
        self.assertEqual(response.data["neighborhood"], "Centro")
        self.assertEqual(response.data["street"], "Rua Doutor Luiz de Freitas Melro")

    @patch("apps.operations.cep_service.requests.get")
    def test_lookup_cep_not_found(self, mock_get):
        mock_response = Mock()
        mock_response.status_code = 404
        mock_get.return_value = mock_response

        response = self.client.get("/api/operations/cep/99999999/")

        self.assertEqual(response.status_code, 404)
        self.assertIn("nao encontrado", response.data["detail"].lower())

    @patch("apps.operations.cep_service.requests.get")
    def test_lookup_cep_timeout(self, mock_get):
        import requests

        mock_get.side_effect = requests.Timeout("timeout")

        response = self.client.get("/api/operations/cep/01310930/")

        self.assertEqual(response.status_code, 503)
        self.assertIn("indisponivel", response.data["detail"].lower())
        self.assertIn("fallback", response.data)

    def test_lookup_cep_invalid_length(self):
        response = self.client.get("/api/operations/cep/12345/")

        self.assertEqual(response.status_code, 400)
        self.assertIn("8 digitos", response.data["detail"].lower())

    def test_operation_create_rejects_invalid_cep(self):
        user = User.objects.create_user(
            username="delegado1",
            password="secret",
            role=UserRole.DELEGADO,
        )
        self.client.force_authenticate(user=user)

        response = self.client.post(
            "/api/operations/operations/",
            {
                "name": "Operacao Teste",
                "date": "2026-05-13",
                "cep": "123",
            },
            format="json",
        )

        self.assertEqual(response.status_code, 400)
        self.assertIn("cep", response.data)
