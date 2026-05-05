from django.utils import timezone
from rest_framework import status, viewsets
from rest_framework.decorators import action
from rest_framework.exceptions import ValidationError
from rest_framework.response import Response

from apps.custody.models import SeizureRecord
from apps.custody.serializers import (
    SeizureRecordCloseSerializer,
    SeizureRecordSerializer,
)


class SeizureRecordViewSet(viewsets.ModelViewSet):
    queryset = SeizureRecord.objects.select_related("operation", "suspect", "form_template").all()
    serializer_class = SeizureRecordSerializer

    def get_queryset(self):
        queryset = super().get_queryset()
        operation = self.request.query_params.get("operation")
        suspect = self.request.query_params.get("suspect")
        status = self.request.query_params.get("status")

        if operation:
            queryset = queryset.filter(operation_id=operation)
        if suspect:
            queryset = queryset.filter(suspect_id=suspect)
        if status:
            queryset = queryset.filter(status=status)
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
        seizure_record.close()
        return Response(self.get_serializer(seizure_record).data)
