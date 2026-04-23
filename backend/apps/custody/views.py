from django.db import transaction
from django.utils import timezone
from rest_framework import status, viewsets
from rest_framework.decorators import action
from rest_framework.exceptions import ValidationError
from rest_framework.response import Response

from apps.custody.models import SeizureAttachment, SeizureRecord, SeizedItem, Suspect
from apps.custody.serializers import (
    SeizureAttachmentSerializer,
    SeizureRecordCloseSerializer,
    SeizureRecordDuplicateSerializer,
    SeizureRecordSerializer,
    SeizedItemSerializer,
    SuspectSerializer,
)


class SuspectViewSet(viewsets.ModelViewSet):
    queryset = Suspect.objects.select_related("operation").all()
    serializer_class = SuspectSerializer

    def perform_create(self, serializer):
        operation = serializer.validated_data["operation"]
        if operation.is_closed:
            raise ValidationError("Nao e permitido criar suspeitos em uma operacao encerrada.")
        serializer.save()

    def perform_update(self, serializer):
        if serializer.instance.operation.is_closed:
            raise ValidationError("Nao e permitido editar suspeitos em uma operacao encerrada.")
        serializer.save()

    def perform_destroy(self, instance):
        if instance.operation.is_closed:
            raise ValidationError("Nao e permitido remover suspeitos em uma operacao encerrada.")
        instance.delete()


class SeizureRecordViewSet(viewsets.ModelViewSet):
    queryset = SeizureRecord.objects.select_related("operation", "suspect", "category").prefetch_related("items", "attachments").all()
    serializer_class = SeizureRecordSerializer

    def perform_create(self, serializer):
        serializer.save(created_by=self.request.user if self.request.user.is_authenticated else None, updated_by=self.request.user if self.request.user.is_authenticated else None)

    def perform_update(self, serializer):
        instance = self.get_object()
        if instance.is_locked():
            raise ValidationError("Nao e permitido alterar um auto encerrado.")
        serializer.save(updated_by=self.request.user if self.request.user.is_authenticated else None)

    def perform_destroy(self, instance):
        if instance.is_locked():
            raise ValidationError("Nao e permitido remover um auto encerrado.")
        instance.delete()

    @action(detail=True, methods=["post"])
    def close(self, request, pk=None):
        seizure_record = self.get_object()
        serializer = SeizureRecordCloseSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        seizure_record.close()
        return Response(self.get_serializer(seizure_record).data)

    @action(detail=True, methods=["post"])
    def duplicate(self, request, pk=None):
        source = self.get_object()
        serializer = SeizureRecordDuplicateSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)

        with transaction.atomic():
            duplicate = SeizureRecord.objects.create(
                operation=source.operation,
                suspect=source.suspect,
                category=source.category,
                title=serializer.validated_data.get("title") or f"{source.title} - copia",
                location_address=source.location_address,
                event_date=serializer.validated_data.get("event_date") or source.event_date,
                status="DRAFT",
                narrative=source.narrative,
                dynamic_fields=source.dynamic_fields,
                duplicate_of=source,
                created_by=request.user if request.user.is_authenticated else None,
                updated_by=request.user if request.user.is_authenticated else None,
            )

            for item in source.items.all():
                SeizedItem.objects.create(
                    seizure_record=duplicate,
                    category=item.category,
                    name=item.name,
                    quantity=item.quantity,
                    dynamic_data=item.dynamic_data,
                    analysis_data=item.analysis_data,
                )

            for attachment in source.attachments.all():
                SeizureAttachment.objects.create(
                    seizure_record=duplicate,
                    file=attachment.file,
                    description=attachment.description,
                    analysis_data=attachment.analysis_data,
                    sort_order=attachment.sort_order,
                )

        return Response(self.get_serializer(duplicate).data, status=status.HTTP_201_CREATED)


class SeizedItemViewSet(viewsets.ModelViewSet):
    queryset = SeizedItem.objects.select_related("seizure_record", "category").all()
    serializer_class = SeizedItemSerializer

    def perform_create(self, serializer):
        seizure_record = serializer.validated_data["seizure_record"]
        if seizure_record.is_locked():
            raise ValidationError("Nao e permitido criar itens em um auto encerrado.")
        serializer.save()

    def perform_update(self, serializer):
        if serializer.instance.seizure_record.is_locked():
            raise ValidationError("Nao e permitido editar itens em um auto encerrado.")
        serializer.save()

    def perform_destroy(self, instance):
        if instance.seizure_record.is_locked():
            raise ValidationError("Nao e permitido remover itens de um auto encerrado.")
        instance.delete()


class SeizureAttachmentViewSet(viewsets.ModelViewSet):
    queryset = SeizureAttachment.objects.select_related("seizure_record").all()
    serializer_class = SeizureAttachmentSerializer

    def perform_create(self, serializer):
        seizure_record = serializer.validated_data["seizure_record"]
        if seizure_record.is_locked():
            raise ValidationError("Nao e permitido anexar arquivos a um auto encerrado.")
        serializer.save()

    def perform_update(self, serializer):
        if serializer.instance.seizure_record.is_locked():
            raise ValidationError("Nao e permitido editar anexos de um auto encerrado.")
        serializer.save()

    def perform_destroy(self, instance):
        if instance.seizure_record.is_locked():
            raise ValidationError("Nao e permitido remover anexos de um auto encerrado.")
        instance.delete()
