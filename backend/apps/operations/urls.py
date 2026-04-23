from django.urls import include, path
from rest_framework.routers import DefaultRouter

from apps.operations.views import OperationMemberViewSet, OperationViewSet, TeamViewSet, SuspectViewSet

router = DefaultRouter()
router.register("operations", OperationViewSet, basename="operation")
router.register("members", OperationMemberViewSet, basename="operation-member")
router.register("teams", TeamViewSet, basename="team")
router.register("suspects", SuspectViewSet, basename="suspect")

urlpatterns = [
    path("", include(router.urls)),
]
