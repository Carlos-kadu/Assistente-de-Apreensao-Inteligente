from django.urls import include, path
from rest_framework.routers import DefaultRouter

from apps.evidence.views import EvidenceRecordViewSet, analyze_image_view, suggest_narrative_view

router = DefaultRouter()
router.register("records", EvidenceRecordViewSet, basename="evidence-record")

urlpatterns = [
    path("analyze-image/", analyze_image_view, name="analyze-image"),
    path("suggest-narrative/", suggest_narrative_view, name="suggest-narrative"),
    path("", include(router.urls)),
]
