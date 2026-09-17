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


@pytest.mark.django_db
def test_admin_can_change_password_with_user_put():
    admin = User.objects.create_user(username='admin_password', password='segura-123', is_admin=True)
    user = User.objects.create_user(username='user_password', password='senha-antiga')
    client = APIClient()
    client.force_authenticate(user=admin)

    response = client.put(
        f'/api/users/users/{user.id}/',
        {'username': user.username, 'password': 'senha-nova-123'},
        format='json',
    )

    assert response.status_code == 200
    assert 'password' not in response.json()
    user.refresh_from_db()
    assert user.password != 'senha-nova-123'
    assert user.check_password('senha-nova-123')
    assert not user.check_password('senha-antiga')


@pytest.mark.django_db
def test_user_patch_without_password_preserves_password():
    admin = User.objects.create_user(username='admin_patch', password='segura-123', is_admin=True)
    user = User.objects.create_user(username='user_patch', password='senha-antiga')
    old_hash = user.password
    client = APIClient()
    client.force_authenticate(user=admin)

    response = client.patch(f'/api/users/users/{user.id}/', {'first_name': 'Novo'}, format='json')

    assert response.status_code == 200
    user.refresh_from_db()
    assert user.first_name == 'Novo'
    assert user.password == old_hash


@pytest.mark.django_db
def test_user_update_rejects_short_password_without_changing_it():
    admin = User.objects.create_user(username='admin_short', password='segura-123', is_admin=True)
    user = User.objects.create_user(username='user_short', password='senha-antiga')
    old_hash = user.password
    client = APIClient()
    client.force_authenticate(user=admin)

    response = client.patch(f'/api/users/users/{user.id}/', {'password': '12345'}, format='json')

    assert response.status_code == 400
    assert 'password' in response.json()
    user.refresh_from_db()
    assert user.password == old_hash


@pytest.mark.django_db
def test_non_admin_cannot_change_another_users_password():
    user = User.objects.create_user(username='user_no_admin', password='segura-123')
    target = User.objects.create_user(username='target_password', password='senha-antiga')
    client = APIClient()
    client.force_authenticate(user=user)

    response = client.patch(f'/api/users/users/{target.id}/', {'password': 'senha-nova-123'}, format='json')

    assert response.status_code == 403
    target.refresh_from_db()
    assert target.check_password('senha-antiga')
