from rest_framework import serializers

from apps.catalog.models import ObjectCategory
from apps.custody.models import SeizureItem, SeizureRecord, SeizureItemAttachment
from apps.operations.serializers import OperationSerializer, SuspectSerializer


class SeizureItemAttachmentSerializer(serializers.ModelSerializer):
    class Meta:
        model = SeizureItemAttachment
        fields = ["id", "file", "created_at"]


class SeizureItemSerializer(serializers.ModelSerializer):
    form_name = serializers.CharField(source="form_template.name", read_only=True)
    form_version = serializers.IntegerField(source="form_template.versao", read_only=True)
    attachments = SeizureItemAttachmentSerializer(many=True, read_only=True)

    class Meta:
        model = SeizureItem
        fields = [
            "id",
            "seizure_record",
            "form_template",
            "form_name",
            "form_version",
            "identifier",
            "respostas_json",
            "attachments",
            "created_at",
            "updated_at",
        ]
        read_only_fields = ["id", "form_name", "form_version", "attachments", "created_at", "updated_at"]

    def validate(self, attrs):
        instance = getattr(self, "instance", None)
        seizure_record = attrs.get("seizure_record") or getattr(instance, "seizure_record", None)
        if seizure_record and seizure_record.is_locked():
            raise serializers.ValidationError("Não é permitido editar itens de um auto em revisão ou encerrado.")
        return attrs


class SeizureRecordSerializer(serializers.ModelSerializer):
    operation_display = OperationSerializer(source="operation", read_only=True)
    suspect_display = SuspectSerializer(source="suspect", read_only=True)
    creator_name = serializers.SerializerMethodField()
    approver_name = serializers.SerializerMethodField()
    is_locked = serializers.SerializerMethodField()
    items = SeizureItemSerializer(many=True, read_only=True)
    items_count = serializers.SerializerMethodField()

    class Meta:
        model = SeizureRecord
        fields = [
            "id",
            "operation",
            "operation_display",
            "suspect",
            "suspect_display",
            "status",
            "created_by",
            "creator_name",
            "approved_by",
            "approver_name",
            "closed_at",
            "created_at",
            "updated_at",
            "is_locked",
            "items",
            "items_count",
        ]
        read_only_fields = [
            "id",
            "created_by",
            "approved_by",
            "status",
            "closed_at",
            "created_at",
            "updated_at",
            "operation_display",
            "suspect_display",
            "creator_name",
            "approver_name",
            "is_locked",
            "items",
            "items_count",
        ]

    def get_is_locked(self, instance):
        return instance.is_locked()

    def get_items_count(self, instance):
        return instance.items.count()

    def get_creator_name(self, instance):
        user = instance.created_by
        if not user:
            return ""
        full_name = (user.get_full_name() or "").strip()
        return full_name or user.username or ""

    def get_approver_name(self, instance):
        user = instance.approved_by
        if not user:
            return ""
        full_name = (user.get_full_name() or "").strip()
        return full_name or user.username or ""

    def validate(self, attrs):
        instance = getattr(self, "instance", None)
        if instance and instance.is_locked():
            raise serializers.ValidationError("Não é permitido editar um auto em revisão, encerrado ou vinculado a operação encerrada.")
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
