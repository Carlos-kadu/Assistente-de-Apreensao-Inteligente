import os
from django.http import FileResponse
from django.core.files.base import ContentFile
from django.db import transaction
from django.shortcuts import get_object_or_404
from django.utils.text import slugify
from django.urls import reverse
from rest_framework import status, viewsets
from rest_framework.decorators import api_view
from rest_framework.response import Response

from apps.custody.models import SeizureRecord, SeizureStatus
from apps.documents.models import GeneratedDocument
from apps.documents.serializers import GeneratedDocumentSerializer
from apps.documents.services.pdf import SeizurePdfBuilder

PDF_TEMPLATE_NAME = "pcdf-auto-apreensao-v1"


class GeneratedDocumentViewSet(viewsets.ReadOnlyModelViewSet):
    queryset = GeneratedDocument.objects.select_related("seizure_record", "generated_by").order_by("-generated_at", "-id")
    serializer_class = GeneratedDocumentSerializer


@api_view(["POST"])
def generate_seizure_pdf_view(request, pk):
    seizure_record = get_object_or_404(
        SeizureRecord.objects.select_related(
            "operation", "suspect", "created_by", "approved_by", "authority_user"
        ).prefetch_related(
            "items__form_template"
        ),
        pk=pk,
    )

    if seizure_record.status != SeizureStatus.CLOSED:
        return Response(
            {"detail": "O PDF so pode ser gerado para autos com status CLOSED."},
            status=status.HTTP_400_BAD_REQUEST,
        )
    missing_fields = seizure_record.missing_required_pdf_fields()
    if missing_fields:
        return Response(
            {
                "detail": "Campos obrigatórios do PDF não preenchidos.",
                "missing_fields": missing_fields,
            },
            status=status.HTTP_400_BAD_REQUEST,
        )

    force_regenerate = str(request.data.get("force_regenerate", "")).strip().lower() in {
        "1",
        "true",
        "yes",
        "sim",
    }
    # Always regenerate to reflect template changes immediately.
    force_regenerate = True

    with transaction.atomic():
        generated = GeneratedDocument.objects.filter(seizure_record=seizure_record).first()
        same_template = generated is not None and generated.template_name == PDF_TEMPLATE_NAME
        if generated is not None and generated.file and same_template and not force_regenerate:
            payload = GeneratedDocumentSerializer(generated).data
            download_path = reverse("download-seizure-pdf", kwargs={"pk": seizure_record.pk})
            payload["download_url"] = request.build_absolute_uri(download_path)
            payload["cached"] = True
            return Response(payload, status=status.HTTP_200_OK)

        pdf_bytes = SeizurePdfBuilder().build(seizure_record)
        base_name = slugify(f"auto-apreensao-{seizure_record.pk}") or f"seizure-{seizure_record.pk}"
        filename = f"{base_name}-{seizure_record.pk}.pdf"

        if generated is None:
            generated = GeneratedDocument(
                seizure_record=seizure_record,
                template_name=PDF_TEMPLATE_NAME,
                generated_by=request.user if request.user.is_authenticated else None,
            )
            generated.save()

        generated.template_name = PDF_TEMPLATE_NAME
        if request.user.is_authenticated:
            generated.generated_by = request.user

        generated.file.save(filename, ContentFile(pdf_bytes), save=True)

    payload = GeneratedDocumentSerializer(generated).data
    download_path = reverse("download-seizure-pdf", kwargs={"pk": seizure_record.pk})
    payload["download_url"] = request.build_absolute_uri(download_path)
    payload["cached"] = False
    return Response(payload, status=status.HTTP_201_CREATED)


@api_view(["GET"])
def download_seizure_pdf_view(request, pk):
    generated = get_object_or_404(
        GeneratedDocument.objects.select_related("seizure_record"),
        seizure_record_id=pk,
    )
    if not generated.file:
        return Response({"detail": "Documento PDF nao encontrado."}, status=status.HTTP_404_NOT_FOUND)

    generated.file.open("rb")
    filename = os.path.basename(generated.file.name) or f"auto-apreensao-{pk}.pdf"
    return FileResponse(generated.file, as_attachment=True, filename=filename)
