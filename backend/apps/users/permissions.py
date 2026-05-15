from rest_framework import permissions


class IsAdminOrSuperuser(permissions.BasePermission):
    """
    Permite acesso de leitura a qualquer usuário autenticado,
    mas apenas administradores ou superusuários podem realizar alterações.
    """
    def has_permission(self, request, view):
        if request.method in permissions.SAFE_METHODS:
            return bool(request.user and request.user.is_authenticated)

        return bool(request.user and (
            request.user.is_staff or
            request.user.is_admin or
            request.user.is_superuser
        ))


class IsDelegateOrAdmin(permissions.BasePermission):
    """
    Permite acesso a delegados, administradores ou superusuários para operações de escrita.
    """
    def has_permission(self, request, view):
        if request.method in permissions.SAFE_METHODS:
            return True

        return bool(
            request.user and (
                request.user.is_staff or
                request.user.is_admin or
                request.user.is_superuser or
                request.user.role == 'delegado'
            )
        )
