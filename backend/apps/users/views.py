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
    queryset = User.objects.all().order_by("username")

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
        memberships = OperationMember.objects.filter(user=user).select_related("operation")
        serializer = OperationMemberSerializer(memberships, many=True)
        return Response(serializer.data)
