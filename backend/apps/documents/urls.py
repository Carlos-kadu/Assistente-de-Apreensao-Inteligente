from django.urls import include, path
from rest_framework.routers import DefaultRouter

from apps.documents.views import (
    GeneratedDocumentViewSet,
    download_seizure_pdf_view,
    generate_seizure_pdf_view,
)

router = DefaultRouter()
router.register("generated", GeneratedDocumentViewSet, basename="generated-document")

urlpatterns = [
    path("seizures/<int:pk>/generate-pdf/", generate_seizure_pdf_view, name="generate-seizure-pdf"),
    path("seizures/<int:pk>/download-pdf/", download_seizure_pdf_view, name="download-seizure-pdf"),
    path("", include(router.urls)),
]
