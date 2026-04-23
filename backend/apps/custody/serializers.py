from rest_framework import serializers

from apps.catalog.models import ObjectCategory
from apps.custody.models import SeizureAttachment, SeizureRecord, SeizureStatus, SeizedItem, Suspect
from apps.operations.serializers import OperationSerializer


class SuspectSerializer(serializers.ModelSerializer):
    class Meta:
        model = Suspect
        fields = "__all__"
        read_only_fields = ["id", "created_at"]


class SeizedItemSerializer(serializers.ModelSerializer):
    category_name = serializers.CharField(source="category.name", read_only=True)

    class Meta:
        model = SeizedItem
        fields = "__all__"
        read_only_fields = ["id", "created_at", "updated_at", "category_name"]


class SeizureAttachmentSerializer(serializers.ModelSerializer):
    class Meta:
        model = SeizureAttachment
        fields = "__all__"
        read_only_fields = ["id", "created_at"]


class SeizureRecordSerializer(serializers.ModelSerializer):
    operation_display = OperationSerializer(source="operation", read_only=True)
    suspect_display = SuspectSerializer(source="suspect", read_only=True)
    category_name = serializers.CharField(source="category.name", read_only=True)
    items = SeizedItemSerializer(many=True, read_only=True)
    attachments = SeizureAttachmentSerializer(many=True, read_only=True)
    is_locked = serializers.SerializerMethodField()

    class Meta:
        model = SeizureRecord
        fields = [
            "id",
            "operation",
            "operation_display",
            "suspect",
            "suspect_display",
            "category",
            "category_name",
            "title",
            "location_address",
            "event_date",
            "status",
            "narrative",
            "dynamic_fields",
            "duplicate_of",
            "created_by",
            "updated_by",
            "closed_at",
            "locked_at",
            "created_at",
            "updated_at",
            "is_locked",
            "items",
            "attachments",
        ]
        read_only_fields = [
            "id",
            "created_by",
            "updated_by",
            "closed_at",
            "locked_at",
            "created_at",
            "updated_at",
            "operation_display",
            "suspect_display",
            "category_name",
            "is_locked",
            "items",
            "attachments",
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
        fields = ["id", "code", "name", "form_schema"]
