import re

from rest_framework import serializers
from apps.operations.models import Operation, OperationApprovalPermission, OperationMember, Team, Suspect
from apps.operations.validators import only_digits, validate_cnpj, validate_cpf
from apps.users.models import UserRole


class SuspectSerializer(serializers.ModelSerializer):
    team_name = serializers.CharField(source="team.name", read_only=True, default="Sem equipe")

    class Meta:
        model = Suspect
        fields = [
            "id",
            "operation",
            "team",
            "team_name",
            "type",
            "name",
            "nickname",
            "cpf",
            "cep",
            "state",
            "city",
            "neighborhood",
            "street",
            "number",
            "complement",
            "latitude",
            "longitude",
            "notes",
            "created_at",
        ]
        read_only_fields = ["id", "created_at", "team_name"]

    def validate(self, attrs):
        suspect_type = attrs.get("type")
        if suspect_type is None and self.instance is not None:
            suspect_type = self.instance.type

        if "cpf" in attrs:
            cpf_value = attrs.get("cpf")
            if isinstance(cpf_value, str):
                attrs["cpf"] = only_digits(cpf_value) or None

        cpf_to_check = attrs.get("cpf")
        if "cpf" not in attrs and self.instance is not None:
            cpf_to_check = self.instance.cpf

        if suspect_type == "PERSON" and cpf_to_check:
            attrs["cpf"] = validate_cpf(cpf_to_check)
        if suspect_type == "COMPANY" and cpf_to_check:
            attrs["cpf"] = validate_cnpj(cpf_to_check)

        if "cep" in attrs and isinstance(attrs["cep"], str):
            cep_digits = only_digits(attrs["cep"])
            attrs["cep"] = f"{cep_digits[:5]}-{cep_digits[5:]}" if len(cep_digits) == 8 else (cep_digits or None)

        for field in ["state", "city", "neighborhood", "street", "number", "complement"]:
            if field in attrs and isinstance(attrs[field], str):
                attrs[field] = attrs[field].strip() or None

        if "state" in attrs and attrs["state"]:
            attrs["state"] = attrs["state"].upper()

        return attrs


class TeamSerializer(serializers.ModelSerializer):
    suspects = SuspectSerializer(many=True, read_only=True)
    members_count = serializers.IntegerField(source="members.count", read_only=True)

    class Meta:
        model = Team
        fields = ["id", "operation", "name", "description", "created_at", "suspects", "members_count"]
        read_only_fields = ["id", "created_at", "members_count"]


class OperationMemberSerializer(serializers.ModelSerializer):
    user_display = serializers.SerializerMethodField()
    user_role = serializers.CharField(source="user.role", read_only=True)
    user_registration_number = serializers.CharField(source="user.registration_number", read_only=True)
    operation_name = serializers.CharField(source="operation.name", read_only=True)
    team_name = serializers.CharField(source="team.name", read_only=True, default="Sem equipe")

    class Meta:
        model = OperationMember
        fields = [
            "id",
            "operation",
            "operation_name",
            "team",
            "team_name",
            "user",
            "user_display",
            "user_role",
            "user_registration_number",
            "created_at",
        ]
        read_only_fields = [
            "id",
            "created_at",
            "user_display",
            "user_role",
            "user_registration_number",
            "operation_name",
            "team_name",
        ]

    def get_user_display(self, obj):
        user = obj.user
        return user.get_full_name() or user.username


class OperationSerializer(serializers.ModelSerializer):
    members = OperationMemberSerializer(many=True, read_only=True)
    teams = TeamSerializer(many=True, read_only=True)
    operation_suspects = SuspectSerializer(many=True, read_only=True)

    class Meta:
        model = Operation
        fields = [
            "id",
            "name",
            "date",
            "description",
            "cep",
            "state",
            "city",
            "neighborhood",
            "street",
            "number",
            "complement",
            "address",
            "latitude",
            "longitude",
            "is_closed",
            "closed_at",
            "created_at",
            "updated_at",
            "members",
            "teams",
            "operation_suspects",
        ]
        read_only_fields = [
            "id",
            "is_closed",
            "closed_at",
            "created_at",
            "updated_at",
            "members",
            "teams",
            "operation_suspects",
        ]

    def validate_cep(self, value):
        if not value:
            return value

        digits = re.sub(r"\D", "", value)
        if len(digits) != 8:
            raise serializers.ValidationError("CEP deve conter exatamente 8 digitos.")
        return f"{digits[:5]}-{digits[5:]}"

    def validate_state(self, value):
        if not value:
            return value

        state = value.strip().upper()
        if len(state) != 2:
            raise serializers.ValidationError("UF deve conter exatamente 2 caracteres.")
        return state

    def validate(self, attrs):
        instance = getattr(self, "instance", None)
        if instance and instance.is_closed:
            raise serializers.ValidationError("Nao e permitido editar uma operacao encerrada.")

        address_fields = ["state", "city", "neighborhood", "street", "number", "complement", "address"]
        for field in address_fields:
            if field in attrs and isinstance(attrs[field], str):
                attrs[field] = attrs[field].strip()

        return attrs


class OperationCloseSerializer(serializers.Serializer):
    reason = serializers.CharField(required=False, allow_blank=True)


class OperationApprovalPermissionSerializer(serializers.ModelSerializer):
    user_display = serializers.SerializerMethodField()
    user_role = serializers.CharField(source="user.role", read_only=True)
    granted_by_display = serializers.SerializerMethodField()

    class Meta:
        model = OperationApprovalPermission
        fields = [
            "id",
            "operation",
            "user",
            "user_display",
            "user_role",
            "granted_by",
            "granted_by_display",
            "granted_at",
        ]
        read_only_fields = ["id", "granted_by", "granted_at", "user_display", "user_role", "granted_by_display"]

    def get_user_display(self, obj):
        return obj.user.get_full_name() or obj.user.username

    def get_granted_by_display(self, obj):
        if not obj.granted_by:
            return ""
        return obj.granted_by.get_full_name() or obj.granted_by.username

    def validate(self, attrs):
        user = attrs.get("user")
        if user and user.role not in [UserRole.AGENTE, UserRole.ESCRIVAO]:
            raise serializers.ValidationError("Somente agentes e escrivaes podem receber permissao de aprovacao.")
        return attrs
