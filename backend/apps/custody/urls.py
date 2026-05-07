from django.urls import path, include
from rest_framework.routers import DefaultRouter

from apps.custody.views import SeizureRecordViewSet
from apps.custody.views import SeizureItemViewSet

app_name = "custody"

router = DefaultRouter()
router.register("records", SeizureRecordViewSet, basename="seizure-record")
router.register("items", SeizureItemViewSet, basename="seizure-item")

urlpatterns = [
    path("", include(router.urls)),
]
