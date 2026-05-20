from django.conf import settings
from django.http import JsonResponse
from django.utils import timezone


class RequestExpirationMiddleware:
    def __init__(self, get_response):
        self.get_response = get_response

    def __call__(self, request):
        expiration_date = getattr(settings, "REQUEST_EXPIRATION_DATE", None)
        if expiration_date is not None and timezone.localdate() >= expiration_date:
            return JsonResponse(
                {"detail": "Servico indisponivel: data limite atingida."},
                status=503,
            )
        return self.get_response(request)
