from rest_framework import viewsets

from apps.catalog.models import DynamicFormTemplate, ObjectCategory
from apps.catalog.serializers import DynamicFormTemplateSerializer, ObjectCategorySerializer


class ObjectCategoryViewSet(viewsets.ModelViewSet):
    queryset = ObjectCategory.objects.all()
    serializer_class = ObjectCategorySerializer


class DynamicFormTemplateViewSet(viewsets.ModelViewSet):
    queryset = DynamicFormTemplate.objects.select_related("category").all()
    serializer_class = DynamicFormTemplateSerializer
