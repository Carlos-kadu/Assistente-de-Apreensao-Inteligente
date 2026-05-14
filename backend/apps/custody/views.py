from rest_framework import viewsets, status
from rest_framework.decorators import action
from rest_framework.permissions import IsAuthenticated
from rest_framework.exceptions import ValidationError
from rest_framework.response import Response
from django.utils import timezone

from apps.custody.models import SeizureItem, SeizureRecord, SeizureStatus
from apps.custody.permissions import CanApproveSeizureRecord, CanManageSeizureRecord
from apps.custody.serializers import (
    SeizureRecordCloseSerializer,
    SeizureItemSerializer,
    SeizureRecordSerializer,
)
from apps.custody.services.ai_analysis import get_ai_service
import json
from asgiref.sync import async_to_sync


class SeizureRecordViewSet(viewsets.ModelViewSet):
    queryset = SeizureRecord.objects.select_related("operation", "suspect", "created_by", "approved_by").prefetch_related(
        "items__form_template"
    ).order_by("-created_at", "-id")
    serializer_class = SeizureRecordSerializer

    def get_permissions(self):
        if self.action in {"create", "update", "partial_update", "destroy"}:
            permission_classes = [IsAuthenticated, CanManageSeizureRecord]
        elif self.action in {"approve", "close", "reject"}:
            permission_classes = [IsAuthenticated, CanApproveSeizureRecord]
        elif self.action == "submit":
            permission_classes = [IsAuthenticated, CanManageSeizureRecord]
        else:
            permission_classes = [IsAuthenticated]
        return [permission() for permission in permission_classes]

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
        return queryset.order_by("-created_at", "-id")

    def perform_create(self, serializer):
        serializer.save(created_by=self.request.user if self.request.user.is_authenticated else None)

    def perform_update(self, serializer):
        instance = self.get_object()
        if instance.is_locked():
            raise ValidationError("Não é permitido alterar um auto encerrado.")
        serializer.save()

    def perform_destroy(self, instance):
        if instance.is_locked():
            raise ValidationError("Não é permitido remover um auto em revisão ou encerrado.")
        instance.delete()

    @action(detail=True, methods=["post"])
    def submit(self, request, pk=None):
        seizure_record = self.get_object()
        self.check_object_permissions(request, seizure_record)
        if seizure_record.operation.is_closed:
            raise ValidationError("Não é permitido finalizar auto de operação encerrada.")
        if seizure_record.status != SeizureStatus.DRAFT:
            raise ValidationError("Apenas autos em rascunho podem ser enviados para revisão.")

        seizure_record.status = SeizureStatus.REVIEW
        seizure_record.approved_by = None
        seizure_record.closed_at = None
        seizure_record.save(update_fields=["status", "approved_by", "closed_at", "updated_at"])
        return Response(self.get_serializer(seizure_record).data)

    @action(detail=True, methods=["post"])
    def approve(self, request, pk=None):
        seizure_record = self.get_object()
        self.check_object_permissions(request, seizure_record)
        serializer = SeizureRecordCloseSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        if seizure_record.status != SeizureStatus.REVIEW:
            raise ValidationError("Apenas autos em revisão podem ser aprovados.")

        seizure_record.status = SeizureStatus.CLOSED
        seizure_record.closed_at = seizure_record.closed_at or timezone.now()
        seizure_record.approved_by = request.user
        seizure_record.save(update_fields=["status", "closed_at", "approved_by", "updated_at"])
        return Response(self.get_serializer(seizure_record).data)

    @action(detail=True, methods=["post"])
    def close(self, request, pk=None):
        return self.approve(request, pk=pk)

    @action(detail=True, methods=["post"])
    def reject(self, request, pk=None):
        seizure_record = self.get_object()
        self.check_object_permissions(request, seizure_record)
        if seizure_record.status != SeizureStatus.REVIEW:
            raise ValidationError("Apenas autos em revisão podem ser reprovados.")

        seizure_record.status = SeizureStatus.DRAFT
        seizure_record.approved_by = None
        seizure_record.closed_at = None
        seizure_record.save(update_fields=["status", "approved_by", "closed_at", "updated_at"])
        return Response(self.get_serializer(seizure_record).data)


class SeizureItemViewSet(viewsets.ModelViewSet):
    queryset = SeizureItem.objects.select_related(
        "seizure_record",
        "form_template",
        "seizure_record__operation",
        "seizure_record__suspect",
    ).order_by("-created_at", "-id")
    serializer_class = SeizureItemSerializer

    def get_queryset(self):
        queryset = super().get_queryset()
        seizure_record = self.request.query_params.get("seizure_record")
        category = self.request.query_params.get("category")
        identifier = self.request.query_params.get("identifier")

        if seizure_record:
            queryset = queryset.filter(seizure_record_id=seizure_record)
        if category:
            queryset = queryset.filter(form_template__category_id=category)
        if identifier:
            queryset = queryset.filter(identifier__icontains=identifier)

        return queryset.order_by("-created_at", "-id")

    def perform_create(self, serializer):
        seizure_record = serializer.validated_data.get("seizure_record")
        if seizure_record and seizure_record.is_locked():
            raise ValidationError("Não é permitido adicionar itens a um auto em revisão ou encerrado.")

        instance = serializer.save()
        self._handle_attachments(instance)

    def perform_update(self, serializer):
        instance = self.get_object()
        if instance.seizure_record.is_locked():
            raise ValidationError("Não é permitido alterar itens de um auto em revisão ou encerrado.")

        updated_instance = serializer.save()
        self._handle_attachments(updated_instance)

    def _handle_attachments(self, item):
        from apps.custody.models import SeizureItemAttachment
        images = self.request.FILES.getlist("images")
        for img in images:
            SeizureItemAttachment.objects.create(item=item, file=img)

        # Remove attachments if requested
        remove_ids = self.request.data.get("remove_attachments")
        if remove_ids:
            # Suporta tanto lista real quanto string separada por virgula
            if isinstance(remove_ids, str):
                remove_ids = remove_ids.split(",")
            elif not isinstance(remove_ids, list):
                remove_ids = [remove_ids]

            SeizureItemAttachment.objects.filter(item=item, id__in=remove_ids).delete()

    @action(detail=True, methods=["post"])
    def rescue(self, request, pk=None):
        """
        Copia os dados e anexos de um item para um novo Auto de Apreensao.
        """
        original_item = self.get_object()
        target_record_id = request.data.get("seizure_record")

        if not target_record_id:
            raise ValidationError("Informe o 'seizure_record' de destino.")

        target_record = SeizureRecord.objects.get(id=target_record_id)
        if target_record.is_locked():
            raise ValidationError("O auto de destino está em revisão ou encerrado.")

        # Duplica o item
        new_item = SeizureItem.objects.create(
            seizure_record=target_record,
            form_template=original_item.form_template,
            identifier=original_item.identifier,
            respostas_json=original_item.respostas_json
        )

        # Duplica os anexos (arquivos físicos)
        from apps.custody.models import SeizureItemAttachment
        for att in original_item.attachments.all():
            SeizureItemAttachment.objects.create(
                item=new_item,
                file=att.file
            )

        return Response(SeizureItemSerializer(new_item).data, status=status.HTTP_201_CREATED)

    @action(detail=False, methods=["post"])
    def analyze(self, request):
        checklist_structure = request.data.get("structure")
        if isinstance(checklist_structure, str):
            checklist_structure = json.loads(checklist_structure)

        images = request.FILES.getlist("images")

        # Suporte a reanalisar usando anexos ja existentes
        attachment_ids = request.data.get("attachment_ids")
        if attachment_ids:
            if isinstance(attachment_ids, str):
                attachment_ids = attachment_ids.split(",")

            from apps.custody.models import SeizureItemAttachment
            existing = SeizureItemAttachment.objects.filter(id__in=attachment_ids)
            for att in existing:
                images.append(att.file)

        if not checklist_structure or not images:
            return Response(
                {"error": "Estrutura do checklist e imagens são obrigatórios."},
                status=status.HTTP_400_BAD_REQUEST
            )

        ai_service = get_ai_service()
        # Chama o serviço assíncrono de forma compatível com o DRF síncrono
        result = async_to_sync(ai_service.analyze_seizure_item)(checklist_structure, images)

        if isinstance(result, dict) and "error" in result:
            return Response(result, status=status.HTTP_500_INTERNAL_SERVER_ERROR)

        return Response(result)
