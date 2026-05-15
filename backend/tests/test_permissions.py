from types import SimpleNamespace

from rest_framework.permissions import SAFE_METHODS

from apps.users.permissions import IsAdminOrSuperuser, IsDelegateOrAdmin


def _request(method: str, user: object):
    return SimpleNamespace(method=method, user=user)


def _user(**kwargs):
    defaults = {
        'is_authenticated': True,
        'is_staff': False,
        'is_admin': False,
        'is_superuser': False,
        'role': 'agente',
    }
    defaults.update(kwargs)
    return SimpleNamespace(**defaults)


def test_is_admin_or_superuser_allows_safe_methods_for_authenticated_user():
    perm = IsAdminOrSuperuser()
    req = _request(SAFE_METHODS[0], _user())

    assert perm.has_permission(req, None) is True


def test_is_admin_or_superuser_denies_write_for_regular_user():
    perm = IsAdminOrSuperuser()
    req = _request('POST', _user())

    assert perm.has_permission(req, None) is False


def test_is_delegate_or_admin_allows_delegate_on_write():
    perm = IsDelegateOrAdmin()
    req = _request('PATCH', _user(role='delegado'))

    assert perm.has_permission(req, None) is True


def test_is_delegate_or_admin_denies_write_for_non_delegate_regular_user():
    perm = IsDelegateOrAdmin()
    req = _request('DELETE', _user(role='agente'))

    assert perm.has_permission(req, None) is False
