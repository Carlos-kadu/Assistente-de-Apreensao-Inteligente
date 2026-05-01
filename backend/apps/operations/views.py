from rest_framework import viewsets, permissions
from rest_framework.decorators import action
from rest_framework.exceptions import ValidationError
from rest_framework.response import Response

from apps.operations.models import Operation, OperationMember, Team, Suspect
from apps.operations.serializers import (
    OperationCloseSerializer,
    OperationMemberSerializer,
    OperationSerializer,
    TeamSerializer,
    SuspectSerializer
)
from apps.users.permissions import IsDelegateOrAdmin


class OperationViewSet(viewsets.ModelViewSet):
    queryset = Operation.objects.prefetch_related("members__user", "teams", "operation_suspects").all()
    serializer_class = OperationSerializer
    permission_classes = [IsDelegateOrAdmin]

    @action(detail=True, methods=["post"])
    def close(self, request, pk=None):
        operation = self.get_object()
        operation.close()
        return Response(self.get_serializer(operation).data)

    @action(detail=True, methods=["post"])
    def reopen(self, request, pk=None):
        operation = self.get_object()
        operation.reopen()
        return Response(self.get_serializer(operation).data)

    def perform_destroy(self, instance):
        if instance.is_closed:
            raise ValidationError("Nao e permitido remover uma operacao encerrada.")
        instance.delete()


class TeamViewSet(viewsets.ModelViewSet):
    queryset = Team.objects.all()
    serializer_class = TeamSerializer
    permission_classes = [IsDelegateOrAdmin]

    def perform_create(self, serializer):
        operation = serializer.validated_data["operation"]
        if operation.is_closed:
            raise ValidationError("Nao e permitido criar equipes em uma operacao encerrada.")
        serializer.save()


class SuspectViewSet(viewsets.ModelViewSet):
    queryset = Suspect.objects.all()
    serializer_class = SuspectSerializer
    permission_classes = [IsDelegateOrAdmin]

    def perform_create(self, serializer):
        operation = serializer.validated_data["operation"]
        if operation.is_closed:
            raise ValidationError("Nao e permitido cadastrar suspeitos em uma operacao encerrada.")

        # Validação: Suspeito já alocado a outra equipe nesta operação
        # Se o suspect for novo, a validação de "mesmo suspeito" (CPF) pode ser feita aqui ou no serializer.
        # Mas o requisito diz: "suspeitos nao possam ser alocados a duas equipes diferenes na operacao"
        # Como o Suspect tem FK para Operation e Team, ele só pode ter UMA team.

        serializer.save()


class OperationMemberViewSet(viewsets.ModelViewSet):
    queryset = OperationMember.objects.select_related("operation", "user", "team").all()
    serializer_class = OperationMemberSerializer

    def perform_create(self, serializer):
        operation = serializer.validated_data["operation"]
        if operation.is_closed:
            raise ValidationError("Nao e permitido alterar membros de uma operacao encerrada.")
        serializer.save()

    def perform_update(self, serializer):
        operation = serializer.instance.operation
        if operation.is_closed:
            raise ValidationError("Nao e permitido alterar membros de uma operacao encerrada.")
        serializer.save()

    def perform_destroy(self, instance):
        if instance.operation.is_closed:
            raise ValidationError("Nao e permitido remover membros de uma operacao encerrada.")
        instance.delete()
