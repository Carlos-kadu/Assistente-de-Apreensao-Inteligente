from django.urls import path, include
from rest_framework.routers import DefaultRouter

from apps.custody.views import SeizureRecordViewSet

app_name = "custody"

router = DefaultRouter()
router.register("records", SeizureRecordViewSet, basename="seizure-record")

urlpatterns = [
    path("", include(router.urls)),
]
