from django.contrib.auth import get_user_model
from rest_framework import mixins, viewsets, permissions
from rest_framework.decorators import action
from rest_framework.response import Response

from apps.users.serializers import UserCreateSerializer, UserSerializer
from apps.users.permissions import IsAdminOrSuperuser
from apps.operations.models import OperationMember
from apps.operations.serializers import OperationMemberSerializer

User = get_user_model()


class UserViewSet(
    mixins.ListModelMixin,
    mixins.CreateModelMixin,
    mixins.RetrieveModelMixin,
    mixins.UpdateModelMixin,
    viewsets.GenericViewSet,
):
    queryset = User.objects.all().order_by("username", "id")

    def get_queryset(self):
        queryset = super().get_queryset()
        search = self.request.query_params.get("search")
        role = self.request.query_params.get("role")
        is_admin = self.request.query_params.get("is_admin")
        is_active = self.request.query_params.get("is_active")
        exclude_operation_permission = self.request.query_params.get("exclude_operation_permission")

        if search:
            from django.db.models import Q
            queryset = queryset.filter(
                Q(username__icontains=search) |
                Q(first_name__icontains=search) |
                Q(last_name__icontains=search)
            )
        if role:
            queryset = queryset.filter(role__iexact=role)
        if is_admin is not None:
            queryset = queryset.filter(is_admin=is_admin.lower() == "true")
        if is_active is not None:
            queryset = queryset.filter(is_active=is_active.lower() == "true")

        if exclude_operation_permission:
            queryset = queryset.exclude(
                operation_approval_permissions__operation_id=exclude_operation_permission
            )

        return queryset.order_by("username", "id")

    def get_permissions(self):
        if self.action == "me":
            return [permissions.IsAuthenticated()]
        return [IsAdminOrSuperuser()]

    def get_serializer_class(self):
        if self.action == "create":
            return UserCreateSerializer
        return UserSerializer

    @action(detail=False, methods=["get"])
    def me(self, request):
        serializer = UserSerializer(request.user)
        return Response(serializer.data)

    @action(detail=True, methods=["get"])
    def memberships(self, request, pk=None):
        user = self.get_object()
        memberships = OperationMember.objects.filter(user=user).select_related(
            "operation"
        ).order_by("operation_id", "id")
        serializer = OperationMemberSerializer(memberships, many=True)
        return Response(serializer.data)
