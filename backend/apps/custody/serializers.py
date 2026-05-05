from rest_framework import serializers

from apps.catalog.models import ObjectCategory
from apps.custody.models import SeizureRecord, SeizureStatus
from apps.operations.serializers import OperationSerializer, SuspectSerializer


class SeizureRecordSerializer(serializers.ModelSerializer):
    operation_display = OperationSerializer(source="operation", read_only=True)
    suspect_display = SuspectSerializer(source="suspect", read_only=True)
    form_name = serializers.CharField(source="form_template.name", read_only=True)
    creator_name = serializers.CharField(source="created_by.get_full_name", read_only=True)
    approver_name = serializers.CharField(source="approved_by.get_full_name", read_only=True)
    is_locked = serializers.SerializerMethodField()

    class Meta:
        model = SeizureRecord
        fields = [
            "id",
            "operation",
            "operation_display",
            "suspect",
            "suspect_display",
            "form_template",
            "form_name",
            "status",
            "respostas_json",
            "created_by",
            "creator_name",
            "approved_by",
            "approver_name",
            "closed_at",
            "created_at",
            "updated_at",
            "is_locked",
        ]
        read_only_fields = [
            "id",
            "created_by",
            "approved_by",
            "closed_at",
            "created_at",
            "updated_at",
            "operation_display",
            "suspect_display",
            "form_name",
            "creator_name",
            "approver_name",
            "is_locked",
        ]

    def get_is_locked(self, instance):
        return instance.is_locked()

    def validate(self, attrs):
        instance = getattr(self, "instance", None)
        if instance and instance.is_locked():
            raise serializers.ValidationError("Nao e permitido editar um auto encerrado ou vinculado a operacao encerrada.")
        return attrs


class SeizureRecordCloseSerializer(serializers.Serializer):
    note = serializers.CharField(required=False, allow_blank=True)


class SeizureRecordDuplicateSerializer(serializers.Serializer):
    title = serializers.CharField(required=False, allow_blank=True)
    event_date = serializers.DateField(required=False)


class ObjectCategoryLookupSerializer(serializers.ModelSerializer):
    class Meta:
        model = ObjectCategory
        fields = ["id", "name"]
