from rest_framework import viewsets, status
from rest_framework.decorators import action
from rest_framework.exceptions import ValidationError
from rest_framework.response import Response

from apps.custody.models import SeizureItem, SeizureRecord
from apps.operations.models import OperationApprovalPermission
from apps.custody.serializers import (
    SeizureRecordCloseSerializer,
    SeizureItemSerializer,
    SeizureRecordSerializer,
)
from apps.custody.services.ai_analysis import AIAnalysisService
import json


class SeizureRecordViewSet(viewsets.ModelViewSet):
    queryset = SeizureRecord.objects.select_related("operation", "suspect", "created_by", "approved_by").prefetch_related(
        "items__form_template"
    ).all()
    serializer_class = SeizureRecordSerializer

    def get_queryset(self):
        queryset = super().get_queryset()
        operation = self.request.query_params.get("operation")
        suspect = self.request.query_params.get("suspect")
        status = self.request.query_params.get("status")
        search = self.request.query_params.get("search")

        if operation:
            queryset = queryset.filter(operation_id=operation)
        if suspect:
            queryset = queryset.filter(suspect_id=suspect)
        if status:
            queryset = queryset.filter(status=status)
        if search:
            queryset = queryset.filter(suspect__name__icontains=search)
        return queryset

    def perform_create(self, serializer):
        serializer.save(created_by=self.request.user if self.request.user.is_authenticated else None)

    def perform_update(self, serializer):
        instance = self.get_object()
        if instance.is_locked():
            raise ValidationError("Nao e permitido alterar um auto encerrado.")
        serializer.save()

    def perform_destroy(self, instance):
        if instance.is_locked():
            raise ValidationError("Nao e permitido remover um auto encerrado.")
        instance.delete()

    @action(detail=True, methods=["post"])
    def close(self, request, pk=None):
        seizure_record = self.get_object()
        serializer = SeizureRecordCloseSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)

        user = request.user
        can_approve = bool(
            user
            and (
                user.is_staff
                or user.is_superuser
                or getattr(user, "is_admin", False)
                or getattr(user, "role", "") == "delegado"
                or OperationApprovalPermission.objects.filter(operation=seizure_record.operation, user=user).exists()
            )
        )
        if not can_approve:
            raise ValidationError("Sem permissao para aprovar este auto nesta operacao.")

        seizure_record.approved_by = user if user.is_authenticated else None
        seizure_record.close()
        seizure_record.save(update_fields=["approved_by", "updated_at"])
        return Response(self.get_serializer(seizure_record).data)


class SeizureItemViewSet(viewsets.ModelViewSet):
    queryset = SeizureItem.objects.select_related("seizure_record", "form_template", "seizure_record__operation", "seizure_record__suspect").all()
    serializer_class = SeizureItemSerializer

    def get_queryset(self):
        queryset = super().get_queryset()
        seizure_record = self.request.query_params.get("seizure_record")
        if seizure_record:
            queryset = queryset.filter(seizure_record_id=seizure_record)
        return queryset

    def perform_create(self, serializer):
        seizure_record = serializer.validated_data.get("seizure_record")
        if seizure_record and seizure_record.is_locked():
            raise ValidationError("Nao e permitido adicionar itens a um auto encerrado.")
        serializer.save()

    def perform_update(self, serializer):
        instance = self.get_object()
        if instance.seizure_record.is_locked():
            raise ValidationError("Nao e permitido alterar itens de um auto encerrado.")
        serializer.save()

    def perform_destroy(self, instance):
        if instance.seizure_record.is_locked():
            raise ValidationError("Nao e permitido remover itens de um auto encerrado.")
        instance.delete()

    @action(detail=False, methods=["post"])
    def analyze(self, request):
        checklist_structure = request.data.get("structure")
        if isinstance(checklist_structure, str):
            checklist_structure = json.loads(checklist_structure)

        images = request.FILES.getlist("images")

        if not checklist_structure or not images:
            return Response(
                {"error": "Estrutura do checklist e imagens sao obrigatorios."},
                status=status.HTTP_400_BAD_REQUEST
            )

        ai_service = AIAnalysisService()
        result = ai_service.analyze_seizure_item(checklist_structure, images)

        if "error" in result:
            return Response(result, status=status.HTTP_500_INTERNAL_SERVER_ERROR)

        return Response(result)
