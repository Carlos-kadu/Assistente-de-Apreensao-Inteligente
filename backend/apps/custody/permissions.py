from rest_framework.permissions import BasePermission

from apps.operations.models import OperationApprovalPermission, OperationMember
from apps.custody.models import SeizureStatus


def _is_delegate_or_admin(user) -> bool:
    return bool(
        user
        and user.is_authenticated
        and (
            user.is_staff
            or user.is_superuser
            or getattr(user, "is_admin", False)
            or getattr(user, "role", "") == "delegado"
        )
    )


class CanManageSeizureRecord(BasePermission):
    message = "Sem permissão para gerenciar este auto de apreensão."

    def has_permission(self, request, view):
        user = request.user
        if not user or not user.is_authenticated:
            return False

        if _is_delegate_or_admin(user):
            return True

        if view.action == "create":
            operation_id = request.data.get("operation")
            if not operation_id:
                self.message = "Operação é obrigatória para criar auto de apreensão."
                return False
            return OperationMember.objects.filter(
                operation_id=operation_id,
                user=user,
            ).exists()

        return True

    def has_object_permission(self, request, view, obj):
        user = request.user
        if not user or not user.is_authenticated:
            return False

        if _is_delegate_or_admin(user):
            return True

        if view.action == "destroy":
            if obj.created_by == user and obj.status == SeizureStatus.DRAFT:
                return True
            self.message = "Apenas delegado/admin ou o relator (em rascunho) pode remover auto de apreensão."
            return False

        return OperationMember.objects.filter(
            operation=obj.operation,
            user=user,
        ).exists()


class CanApproveSeizureRecord(BasePermission):
    message = "Sem permissão para aprovar este auto nesta operação."

    def has_permission(self, request, view):
        user = request.user
        return bool(user and user.is_authenticated)

    def has_object_permission(self, request, view, obj):
        user = request.user
        if _is_delegate_or_admin(user):
            return True

        return OperationApprovalPermission.objects.filter(
            operation=obj.operation,
            user=user,
        ).exists()
