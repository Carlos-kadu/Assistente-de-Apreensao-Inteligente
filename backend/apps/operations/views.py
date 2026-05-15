from django.db import transaction
from rest_framework import viewsets, permissions, status, serializers
from rest_framework.decorators import action, api_view, permission_classes
from rest_framework.exceptions import ValidationError
from rest_framework.response import Response
from drf_spectacular.utils import extend_schema, inline_serializer

from apps.operations.cep_service import (
    BrasilApiCepClient,
    CepInvalidError,
    CepNotFoundError,
    CepServiceUnavailableError,
)
from apps.operations.cnpj_service import (
    CnpjInvalidError,
    CnpjNotFoundError,
    CnpjServiceUnavailableError,
    OpenCnpjClient,
)
from apps.operations.models import Operation, OperationApprovalPermission, OperationMember, Team, Suspect
from apps.operations.serializers import (
    OperationApprovalPermissionSerializer,
    OperationMemberSerializer,
    OperationSerializer,
    TeamSerializer,
    SuspectSerializer
)
from apps.users.permissions import IsAdminOrSuperuser, IsDelegateOrAdmin


@api_view(["GET"])
@permission_classes([permissions.AllowAny])
def cep_lookup_view(request, cep):
    client = BrasilApiCepClient()
    try:
        result = client.lookup(cep)
    except CepInvalidError as exc:
        return Response({"detail": str(exc)}, status=status.HTTP_400_BAD_REQUEST)
    except CepNotFoundError as exc:
        return Response({"detail": str(exc)}, status=status.HTTP_404_NOT_FOUND)
    except CepServiceUnavailableError as exc:
        return Response(
            {
                "detail": str(exc),
                "fallback": "Preencha o endereco manualmente e tente novamente mais tarde.",
            },
            status=status.HTTP_503_SERVICE_UNAVAILABLE,
        )

    return Response(
        {
            "cep": result.cep,
            "state": result.state,
            "city": result.city,
            "neighborhood": result.neighborhood,
            "street": result.street,
            "latitude": result.latitude,
            "longitude": result.longitude,
        }
    )


@api_view(["GET"])
@permission_classes([permissions.IsAuthenticated])
def cnpj_lookup_view(request, cnpj):
    client = OpenCnpjClient()
    try:
        result = client.lookup(cnpj)
    except CnpjInvalidError as exc:
        return Response({"detail": str(exc)}, status=status.HTTP_400_BAD_REQUEST)
    except CnpjNotFoundError as exc:
        return Response({"detail": str(exc)}, status=status.HTTP_404_NOT_FOUND)
    except CnpjServiceUnavailableError as exc:
        return Response(
            {
                "detail": str(exc),
                "fallback": "Preencha os dados manualmente e tente novamente mais tarde.",
            },
            status=status.HTTP_503_SERVICE_UNAVAILABLE,
        )

    return Response(
        {
            "cnpj": result.cnpj,
            "razao_social": result.razao_social,
            "nome_fantasia": result.nome_fantasia,
            "situacao_cadastral": result.situacao_cadastral,
            "data_abertura": result.data_abertura,
            "porte": result.porte,
            "capital_social": result.capital_social,
            "cnae_fiscal_descricao": result.cnae_fiscal_descricao,
            "address": result.address,
            "socios": result.socios,
        }
    )


class OperationViewSet(viewsets.ModelViewSet):
    queryset = Operation.objects.prefetch_related(
        "members__user", "teams", "operation_suspects"
    ).order_by("-date", "-id")
    serializer_class = OperationSerializer
    permission_classes = [IsDelegateOrAdmin]

    def get_queryset(self):
        queryset = super().get_queryset()
        name = self.request.query_params.get("name")
        city = self.request.query_params.get("city")
        is_closed = self.request.query_params.get("is_closed")

        if name:
            queryset = queryset.filter(name__icontains=name)
        if city:
            queryset = queryset.filter(city__icontains=city)
        if is_closed is not None:
            queryset = queryset.filter(is_closed=is_closed.lower() == "true")

        return queryset.order_by("-date", "-id")

    @extend_schema(
        summary="Encerrar operação",
        description="Marca a operação como encerrada.",
        responses={200: OperationSerializer},
    )
    @action(detail=True, methods=["post"])
    def close(self, request, pk=None):
        operation = self.get_object()
        operation.close()
        return Response(self.get_serializer(operation).data)

    @extend_schema(
        summary="Reabrir operação",
        description="Reabre uma operação previamente encerrada.",
        responses={200: OperationSerializer},
    )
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
    queryset = Team.objects.all().order_by("name", "id")
    serializer_class = TeamSerializer
    permission_classes = [IsDelegateOrAdmin]

    def perform_create(self, serializer):
        operation = serializer.validated_data["operation"]
        if operation.is_closed:
            raise ValidationError("Nao e permitido criar equipes em uma operacao encerrada.")
        serializer.save()

    def perform_update(self, serializer):
        operation = serializer.instance.operation
        if operation.is_closed:
            raise ValidationError("Nao e permitido alterar equipes de uma operacao encerrada.")
        serializer.save()

    def perform_destroy(self, instance):
        if instance.operation.is_closed:
            raise ValidationError("Nao e permitido remover equipes de uma operacao encerrada.")
        instance.delete()


class SuspectViewSet(viewsets.ModelViewSet):
    queryset = Suspect.objects.all().order_by("name", "id")
    serializer_class = SuspectSerializer
    permission_classes = [IsDelegateOrAdmin]

    def get_queryset(self):
        queryset = super().get_queryset()
        operation_id = self.request.query_params.get("operation")
        if operation_id:
            queryset = queryset.filter(operation_id=operation_id)
        return queryset.order_by("name", "id")

    def perform_create(self, serializer):
        operation = serializer.validated_data["operation"]
        if operation.is_closed:
            raise ValidationError("Nao e permitido cadastrar suspeitos em uma operacao encerrada.")

        serializer.save()

    def perform_update(self, serializer):
        operation = serializer.instance.operation
        if operation.is_closed:
            raise ValidationError("Nao e permitido editar suspeitos em uma operacao encerrada.")
        serializer.save()

    def perform_destroy(self, instance):
        if instance.operation.is_closed:
            raise ValidationError("Nao e permitido remover suspeitos de uma operacao encerrada.")
        instance.delete()

    @action(detail=False, methods=["post"], url_path="bulk-update-team")
    def bulk_update_team(self, request):
        team_id = request.data.get("team")
        suspect_ids = request.data.get("suspects", [])

        if not suspect_ids:
            return Response({"error": "Campo 'suspects' e obrigatorio."}, status=status.HTTP_400_BAD_REQUEST)

        suspects = list(
            Suspect.objects.select_related("operation").filter(id__in=suspect_ids)
        )
        if not suspects:
            return Response({"error": "Nenhum alvo encontrado."}, status=status.HTTP_404_NOT_FOUND)

        operation_ids = {suspect.operation_id for suspect in suspects}
        if len(operation_ids) != 1:
            return Response(
                {"error": "Todos os alvos devem pertencer a mesma operacao."},
                status=status.HTTP_400_BAD_REQUEST,
            )

        operation = suspects[0].operation
        if operation.is_closed:
            return Response(
                {"error": "Nao e permitido alterar equipes em uma operacao encerrada."},
                status=status.HTTP_400_BAD_REQUEST,
            )

        if team_id is not None:
            team = Team.objects.filter(id=team_id).first()
            if not team:
                return Response({"error": "Equipe nao encontrada."}, status=status.HTTP_404_NOT_FOUND)
            if team.operation_id != operation.id:
                return Response(
                    {"error": "Equipe informada nao pertence a operacao dos alvos."},
                    status=status.HTTP_400_BAD_REQUEST,
                )

        Suspect.objects.filter(id__in=suspect_ids).update(team_id=team_id)
        return Response(status=status.HTTP_200_OK)


class OperationMemberViewSet(viewsets.ModelViewSet):
    queryset = OperationMember.objects.select_related(
        "operation", "user", "team"
    ).order_by("operation_id", "user_id", "id")
    serializer_class = OperationMemberSerializer
    permission_classes = [IsAdminOrSuperuser]

    def get_queryset(self):
        queryset = super().get_queryset()
        operation_id = self.request.query_params.get("operation")
        if operation_id:
            queryset = queryset.filter(operation_id=operation_id)
        return queryset.order_by("operation_id", "user_id", "id")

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

    @extend_schema(
        summary="Remover membros em lote",
        description="Remove vínculos de integrantes por lista de IDs de memberships.",
        request=inline_serializer(
            name="OperationMemberBulkDeleteRequest",
            fields={
                "ids": serializers.ListField(child=serializers.IntegerField(), allow_empty=False),
            },
        ),
        responses={204: None},
    )
    @action(detail=False, methods=["post"], url_path="bulk-delete")
    def bulk_delete(self, request):
        ids = request.data.get("ids", [])
        if not ids:
            return Response({"error": "Campo 'ids' e obrigatorio."}, status=status.HTTP_400_BAD_REQUEST)

        if OperationMember.objects.filter(id__in=ids, operation__is_closed=True).exists():
            return Response(
                {"error": "Nao e permitido alterar membros de uma operacao encerrada."},
                status=status.HTTP_400_BAD_REQUEST,
            )

        OperationMember.objects.filter(id__in=ids).delete()
        return Response(status=status.HTTP_204_NO_CONTENT)

    @extend_schema(
        summary="Adicionar integrantes em lote",
        description="Cria vínculos de usuários em uma equipe da operação. Se já existir vínculo, atualiza a equipe.",
        request=inline_serializer(
            name="OperationMemberBulkCreateRequest",
            fields={
                "operation": serializers.IntegerField(),
                "team": serializers.IntegerField(),
                "users": serializers.ListField(child=serializers.IntegerField(), allow_empty=False),
            },
        ),
        responses={201: OperationMemberSerializer(many=True)},
    )
    @action(detail=False, methods=["post"], url_path="bulk-create")
    def bulk_create(self, request):
        operation_id = request.data.get("operation")
        team_id = request.data.get("team")
        user_ids = request.data.get("users", [])

        if not operation_id or not team_id or not user_ids:
            return Response(
                {"error": "Campos 'operation', 'team' e 'users' sao obrigatorios."},
                status=status.HTTP_400_BAD_REQUEST
            )

        operation = Operation.objects.filter(id=operation_id).first()
        if not operation:
            return Response({"error": "Operacao nao encontrada."}, status=status.HTTP_404_NOT_FOUND)

        if operation.is_closed:
            return Response({"error": "Operacao encerrada."}, status=status.HTTP_400_BAD_REQUEST)

        created_members = []
        with transaction.atomic():
            for user_id in user_ids:
                member, created = OperationMember.objects.get_or_create(
                    operation_id=operation_id,
                    user_id=user_id,
                    defaults={"team_id": team_id}
                )
                if not created:
                    member.team_id = team_id
                    member.save()
                created_members.append(member)

        serializer = self.get_serializer(created_members, many=True)
        return Response(serializer.data, status=status.HTTP_201_CREATED)


class OperationApprovalPermissionViewSet(viewsets.ModelViewSet):
    queryset = OperationApprovalPermission.objects.select_related(
        "operation", "user", "granted_by"
    ).order_by("operation_id", "user_id", "id")
    serializer_class = OperationApprovalPermissionSerializer
    permission_classes = [IsDelegateOrAdmin]

    def get_queryset(self):
        queryset = super().get_queryset()
        operation_id = self.request.query_params.get("operation")
        if operation_id:
            queryset = queryset.filter(operation_id=operation_id)
        return queryset.order_by("operation_id", "user_id", "id")

    def perform_create(self, serializer):
        operation = serializer.validated_data["operation"]
        if operation.is_closed:
            raise ValidationError("Nao e permitido alterar permissoes de aprovacao em uma operacao encerrada.")
        serializer.save(granted_by=self.request.user if self.request.user.is_authenticated else None)

    def perform_update(self, serializer):
        operation = serializer.instance.operation
        if operation.is_closed:
            raise ValidationError("Nao e permitido alterar permissoes de aprovacao em uma operacao encerrada.")
        serializer.save(granted_by=self.request.user if self.request.user.is_authenticated else None)

    def perform_destroy(self, instance):
        if instance.operation.is_closed:
            raise ValidationError("Nao e permitido alterar permissoes de aprovacao em uma operacao encerrada.")
        instance.delete()

    @extend_schema(
        summary="Conceder permissões de aprovação em lote",
        description="Concede permissões de aprovação para múltiplos usuários na operação.",
        request=inline_serializer(
            name="OperationApprovalPermissionBulkCreateRequest",
            fields={
                "operation": serializers.IntegerField(),
                "users": serializers.ListField(child=serializers.IntegerField(), allow_empty=False),
            },
        ),
        responses={201: OperationApprovalPermissionSerializer(many=True)},
    )
    @action(detail=False, methods=["post"], url_path="bulk-create")
    def bulk_create(self, request):
        operation_id = request.data.get("operation")
        user_ids = request.data.get("users", [])

        if not operation_id or not user_ids:
            return Response(
                {"error": "Campos 'operation' e 'users' sao obrigatorios."},
                status=status.HTTP_400_BAD_REQUEST
            )

        operation = Operation.objects.filter(id=operation_id).first()
        if not operation:
            return Response({"error": "Operacao nao encontrada."}, status=status.HTTP_404_NOT_FOUND)
        if operation.is_closed:
            return Response(
                {"error": "Nao e permitido alterar permissoes de aprovacao em uma operacao encerrada."},
                status=status.HTTP_400_BAD_REQUEST,
            )

        granted_by = request.user if request.user.is_authenticated else None

        created_permissions = []
        with transaction.atomic():
            for user_id in user_ids:
                permission, created = OperationApprovalPermission.objects.get_or_create(
                    operation_id=operation_id,
                    user_id=user_id,
                    defaults={"granted_by": granted_by}
                )
                created_permissions.append(permission)

        serializer = self.get_serializer(created_permissions, many=True)
        return Response(serializer.data, status=status.HTTP_201_CREATED)
