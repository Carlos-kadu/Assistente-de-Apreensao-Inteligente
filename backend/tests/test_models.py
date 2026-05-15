from datetime import date

import pytest

from apps.operations.models import Operation


@pytest.mark.django_db
def test_operation_close_and_reopen():
    operation = Operation.objects.create(name="Operacao Teste", date=date(2026, 1, 1))

    operation.close()
    operation.refresh_from_db()

    assert operation.is_closed is True
    assert operation.closed_at is not None

    operation.reopen()
    operation.refresh_from_db()

    assert operation.is_closed is False
    assert operation.closed_at is None
