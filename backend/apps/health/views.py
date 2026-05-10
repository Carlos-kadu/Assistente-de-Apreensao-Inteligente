from rest_framework.response import Response
from rest_framework.views import APIView
from rest_framework.permissions import IsAuthenticated

from apps.operations.models import Operation, Suspect
from apps.custody.models import SeizureRecord, SeizureItem


class HealthCheckView(APIView):
    authentication_classes = []
    permission_classes = []

    def get(self, request):
        return Response({"status": "ok", "service": "apreensao-inteligente-api"})


class SystemStatsView(APIView):
    permission_classes = [IsAuthenticated]

    def get(self, request):
        data = {
            "operations_count": Operation.objects.count(),
            "suspects_count": Suspect.objects.count(),
            "seizure_records_count": SeizureRecord.objects.count(),
            "seizure_items_count": SeizureItem.objects.count(),
        }
        return Response(data)
