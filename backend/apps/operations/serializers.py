from rest_framework import serializers
from apps.operations.models import Operation, OperationMember, Team, Suspect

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
            "latitude",
            "longitude",
            "notes",
            "created_at",
        ]
        read_only_fields = ["id", "created_at", "team_name"]

class TeamSerializer(serializers.ModelSerializer):
    suspects = SuspectSerializer(many=True, read_only=True)
    members_count = serializers.IntegerField(source="members.count", read_only=True)

    class Meta:
        model = Team
        fields = ["id", "operation", "name", "description", "created_at", "suspects", "members_count"]
        read_only_fields = ["id", "created_at", "members_count"]

class OperationMemberSerializer(serializers.ModelSerializer):
    role_display = serializers.CharField(source="get_role_display", read_only=True)
    user_display = serializers.CharField(source="user.get_username", read_only=True)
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
            "role",
            "role_display",
            "is_primary",
            "created_at",
        ]
        read_only_fields = ["id", "created_at", "user_display", "role_display", "operation_name", "team_name"]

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
        read_only_fields = ["id", "is_closed", "closed_at", "created_at", "updated_at", "members", "teams", "operation_suspects"]

    def validate(self, attrs):
        instance = getattr(self, "instance", None)
        if instance and instance.is_closed:
            raise serializers.ValidationError("Nao e permitido editar uma operacao encerrada.")
        return attrs

class OperationCloseSerializer(serializers.Serializer):
    reason = serializers.CharField(required=False, allow_blank=True)
