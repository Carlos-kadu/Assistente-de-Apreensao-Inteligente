from django.core.files.base import ContentFile
from django.db import transaction
from django.shortcuts import get_object_or_404
from django.utils.text import slugify
from rest_framework import status, viewsets
from rest_framework.decorators import api_view
from rest_framework.response import Response

from apps.custody.models import SeizureRecord
from apps.documents.models import GeneratedDocument
from apps.documents.serializers import GeneratedDocumentSerializer
from apps.documents.services.pdf import SeizurePdfBuilder


class GeneratedDocumentViewSet(viewsets.ReadOnlyModelViewSet):
    queryset = GeneratedDocument.objects.select_related("seizure_record", "generated_by").order_by("-generated_at", "-id")
    serializer_class = GeneratedDocumentSerializer


@api_view(["POST"])
def generate_seizure_pdf_view(request, pk):
    seizure_record = get_object_or_404(
        SeizureRecord.objects.select_related("operation", "suspect", "created_by", "approved_by").prefetch_related(
            "items__form_template"
        ),
        pk=pk,
    )

    if not seizure_record.is_locked():
        return Response(
            {"detail": "O PDF pode ser gerado somente apos o encerramento do auto."},
            status=status.HTTP_400_BAD_REQUEST,
        )

    pdf_bytes = SeizurePdfBuilder().build(seizure_record)
    base_name = slugify(f"auto-apreensao-{seizure_record.pk}") or f"seizure-{seizure_record.pk}"
    filename = f"{base_name}-{seizure_record.pk}.pdf"

    with transaction.atomic():
        generated = GeneratedDocument.objects.filter(seizure_record=seizure_record).first()
        if generated is None:
            generated = GeneratedDocument(
                seizure_record=seizure_record,
                template_name="pcdf-auto-apreensao",
                generated_by=request.user if request.user.is_authenticated else None,
            )
            generated.save()

        generated.template_name = "pcdf-auto-apreensao"
        if request.user.is_authenticated:
            generated.generated_by = request.user

        generated.file.save(filename, ContentFile(pdf_bytes), save=True)

    return Response(GeneratedDocumentSerializer(generated).data, status=status.HTTP_201_CREATED)
