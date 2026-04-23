from rest_framework import status, viewsets
from rest_framework.decorators import api_view
from rest_framework.response import Response

from apps.evidence.models import EvidenceRecord
from apps.evidence.serializers import (
    AnalyzeImageInputSerializer,
    EvidenceRecordSerializer,
    SuggestNarrativeInputSerializer,
)
from apps.evidence.services.image_analysis import EvidenceImageAnalysisService
from apps.evidence.services.llm_provider import LLMProviderClient


class EvidenceRecordViewSet(viewsets.ModelViewSet):
    queryset = EvidenceRecord.objects.all().order_by("-captured_at")
    serializer_class = EvidenceRecordSerializer


@api_view(["POST"])
def suggest_narrative_view(request):
    serializer = SuggestNarrativeInputSerializer(data=request.data)
    serializer.is_valid(raise_exception=True)

    llm_client = LLMProviderClient()
    try:
        narrative, raw = llm_client.suggest_narrative(serializer.validated_data)
    except Exception as exc:
        return Response(
            {"detail": "Falha ao consultar provedor de IA", "error": str(exc)},
            status=status.HTTP_502_BAD_GATEWAY,
        )

    return Response({"narrative": narrative, "llm_raw_response": raw})


@api_view(["POST"])
def analyze_image_view(request):
    serializer = AnalyzeImageInputSerializer(data=request.data)
    serializer.is_valid(raise_exception=True)

    analysis_service = EvidenceImageAnalysisService()
    analysis = analysis_service.analyze(serializer.validated_data["image"])
    return Response(analysis)
