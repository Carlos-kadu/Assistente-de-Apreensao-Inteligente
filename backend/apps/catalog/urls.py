from django.urls import include, path
from rest_framework.routers import DefaultRouter

from apps.catalog.views import DynamicFormTemplateViewSet, ObjectCategoryViewSet

router = DefaultRouter()
router.register("categories", ObjectCategoryViewSet, basename="object-category")
router.register("forms", DynamicFormTemplateViewSet, basename="dynamic-form-template")

urlpatterns = [
    path("", include(router.urls)),
]
