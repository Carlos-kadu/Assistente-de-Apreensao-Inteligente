from rest_framework import serializers

from apps.catalog.models import ObjectCategory
from apps.custody.models import SeizureItem, SeizureRecord, SeizureItemAttachment
from apps.operations.serializers import SuspectSerializer


class SeizureOperationDisplaySerializer(serializers.Serializer):
    id = serializers.IntegerField()
    name = serializers.CharField()
    date = serializers.DateField()
    description = serializers.CharField(allow_blank=True, allow_null=True)
    cep = serializers.CharField(allow_blank=True, allow_null=True)
    state = serializers.CharField(allow_blank=True, allow_null=True)
    city = serializers.CharField(allow_blank=True, allow_null=True)
    neighborhood = serializers.CharField(allow_blank=True, allow_null=True)
    street = serializers.CharField(allow_blank=True, allow_null=True)
    number = serializers.CharField(allow_blank=True, allow_null=True)
    complement = serializers.CharField(allow_blank=True, allow_null=True)
    address = serializers.CharField(allow_blank=True, allow_null=True)
    is_closed = serializers.BooleanField()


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
    operation_display = SeizureOperationDisplaySerializer(source="operation", read_only=True)
    suspect_display = SuspectSerializer(source="suspect", read_only=True)
    creator_name = serializers.SerializerMethodField()
    approver_name = serializers.SerializerMethodField()
    is_locked = serializers.SerializerMethodField()
    items = SeizureItemSerializer(many=True, read_only=True)
    items_count = serializers.SerializerMethodField()
    authority_name = serializers.SerializerMethodField()
    team_members = serializers.SerializerMethodField()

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
            "document_number",
            "process_number",
            "protocol_number",
            "warrant_number",
            "issuing_court",
            "judge_name",
            "diligence_date",
            "diligence_city",
            "diligence_address_text",
            "linked_person_text",
            "authority_user",
            "authority_name_text",
            "authority_registration_text",
            "authority_name",
            "team_name_text",
            "forced_entry_required",
            "forced_entry_notes",
            "force_against_property_required",
            "force_against_property_notes",
            "resident_absent",
            "resident_absent_notes",
            "complementary_notes",
            "resident_present",
            "resident_name",
            "resident_cpf",
            "resident_rg",
            "resident_parent_1",
            "resident_parent_2",
            "resident_phone",
            "officers_json",
            "witnesses_json",
            "absent_resident_witness_json",
            "closed_at",
            "created_at",
            "updated_at",
            "is_locked",
            "items",
            "items_count",
            "team_members",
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
            "authority_name",
            "is_locked",
            "items",
            "items_count",
            "team_members",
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

    def get_authority_name(self, instance):
        user = instance.authority_user
        if not user:
            return ""
        full_name = (user.get_full_name() or "").strip()
        return full_name or user.username or ""

    def get_team_members(self, instance):
        operation = instance.operation
        suspect = instance.suspect
        queryset = operation.members.select_related("user", "team").order_by("user__username")
        if suspect and suspect.team_id:
            queryset = queryset.filter(team_id=suspect.team_id)

        members = []
        for membership in queryset:
            user = membership.user
            members.append(
                {
                    "user_id": user.id,
                    "name": (user.get_full_name() or user.username or "").strip(),
                    "registration_number": user.registration_number,
                    "role": user.role,
                    "role_display": user.get_role_display(),
                    "team_id": membership.team_id,
                    "team_name": membership.team.name if membership.team else None,
                }
            )
        return members

    def validate(self, attrs):
        instance = getattr(self, "instance", None)
        if instance and instance.is_locked():
            raise serializers.ValidationError(
                "Não é permitido editar um auto em revisão, encerrado ou vinculado a operação encerrada."
            )
        witnesses = attrs.get("witnesses_json")
        if witnesses is not None and not isinstance(witnesses, list):
            raise serializers.ValidationError({"witnesses_json": "Informe uma lista de testemunhas."})
        officers = attrs.get("officers_json")
        if officers is not None and not isinstance(officers, list):
            raise serializers.ValidationError({"officers_json": "Informe uma lista de policiais participantes."})
        absent_witness = attrs.get("absent_resident_witness_json")
        if absent_witness is not None and not isinstance(absent_witness, dict):
            raise serializers.ValidationError(
                {"absent_resident_witness_json": "Informe um objeto com dados da testemunha de morador ausente."}
            )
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
