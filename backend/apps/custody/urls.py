from django.urls import include, path
from rest_framework.routers import DefaultRouter

from apps.custody.views import SeizureAttachmentViewSet, SeizureRecordViewSet, SeizedItemViewSet

router = DefaultRouter()
router.register("records", SeizureRecordViewSet, basename="seizure-record")
router.register("items", SeizedItemViewSet, basename="seized-item")
router.register("attachments", SeizureAttachmentViewSet, basename="seizure-attachment")

urlpatterns = [
    path("", include(router.urls)),
]
