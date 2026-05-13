from django.urls import include, path
from rest_framework.routers import DefaultRouter

from apps.operations.views import (
    OperationApprovalPermissionViewSet,
    OperationMemberViewSet,
    OperationViewSet,
    TeamViewSet,
    SuspectViewSet,
    cnpj_lookup_view,
    cep_lookup_view,
)

router = DefaultRouter()
router.register("operations", OperationViewSet, basename="operation")
router.register("members", OperationMemberViewSet, basename="operation-member")
router.register("approval-permissions", OperationApprovalPermissionViewSet, basename="operation-approval-permission")
router.register("teams", TeamViewSet, basename="team")
router.register("suspects", SuspectViewSet, basename="suspect")

urlpatterns = [
    path("cep/<str:cep>/", cep_lookup_view, name="operations-cep-lookup"),
    path("cnpj/<str:cnpj>/", cnpj_lookup_view, name="operations-cnpj-lookup"),
    path("", include(router.urls)),
]
