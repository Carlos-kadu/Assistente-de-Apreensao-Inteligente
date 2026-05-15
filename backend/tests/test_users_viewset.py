import pytest
from django.contrib.auth import get_user_model
from rest_framework.test import APIClient

from apps.operations.models import Operation, OperationApprovalPermission

User = get_user_model()


@pytest.mark.django_db
def test_users_me_returns_authenticated_user_data():
    user = User.objects.create_user(
        username='tester_me',
        password='segura-123',
        first_name='Teste',
        last_name='Usuario',
    )
    client = APIClient()
    client.force_authenticate(user=user)

    response = client.get('/api/users/users/me/')

    assert response.status_code == 200
    payload = response.json()
    assert payload['username'] == 'tester_me'


@pytest.mark.django_db
def test_users_me_requires_authentication():
    client = APIClient()

    response = client.get('/api/users/users/me/')

    assert response.status_code == 401


@pytest.mark.django_db
def test_users_list_filters_by_search_role_admin_and_active():
    admin = User.objects.create_user(
        username='admin_root',
        password='segura-123',
        is_admin=True,
    )
    client = APIClient()
    client.force_authenticate(user=admin)

    User.objects.create_user(
        username='agente_ativo',
        password='segura-123',
        first_name='Joao',
        role='agente',
        is_admin=False,
        is_active=True,
    )
    User.objects.create_user(
        username='delegado_inativo',
        password='segura-123',
        first_name='Maria',
        role='delegado',
        is_admin=True,
        is_active=False,
    )

    response = client.get(
        '/api/users/users/',
        {
            'search': 'joao',
            'role': 'agente',
            'is_admin': 'false',
            'is_active': 'true',
        },
    )

    assert response.status_code == 200
    payload = response.json()
    results = payload if isinstance(payload, list) else payload.get('results', [])
    assert len(results) == 1
    assert results[0]['username'] == 'agente_ativo'


@pytest.mark.django_db
def test_users_list_excludes_users_with_operation_approval_permission():
    admin = User.objects.create_user(
        username='admin_filter',
        password='segura-123',
        is_admin=True,
    )
    user_with_permission = User.objects.create_user(
        username='tem_permissao',
        password='segura-123',
        role='agente',
    )
    User.objects.create_user(
        username='sem_permissao',
        password='segura-123',
        role='agente',
    )
    operation = Operation.objects.create(name='Operacao Filtro', date='2026-05-15')
    OperationApprovalPermission.objects.create(
        operation=operation,
        user=user_with_permission,
        granted_by=admin,
    )

    client = APIClient()
    client.force_authenticate(user=admin)

    response = client.get(
        '/api/users/users/',
        {'exclude_operation_permission': operation.id},
    )

    assert response.status_code == 200
    payload = response.json()
    results = payload if isinstance(payload, list) else payload.get('results', [])
    usernames = {item['username'] for item in results}
    assert 'tem_permissao' not in usernames
    assert 'sem_permissao' in usernames
