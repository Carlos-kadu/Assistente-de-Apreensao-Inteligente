from rest_framework import viewsets, status
from rest_framework.decorators import action
from rest_framework.response import Response
from rest_framework.exceptions import ValidationError
from drf_spectacular.utils import extend_schema

from apps.catalog.models import DynamicFormTemplate, ObjectCategory
from apps.catalog.serializers import DynamicFormTemplateSerializer, ObjectCategorySerializer
from apps.users.permissions import IsAdminOrSuperuser


class ObjectCategoryViewSet(viewsets.ModelViewSet):
    queryset = ObjectCategory.objects.all()
    serializer_class = ObjectCategorySerializer
    pagination_class = None
    permission_classes = [IsAdminOrSuperuser]

    def get_queryset(self):
        queryset = super().get_queryset()
        name = self.request.query_params.get("name")
        is_active = self.request.query_params.get("is_active")

        if name:
            queryset = queryset.filter(name__icontains=name)
        if is_active is not None:
            queryset = queryset.filter(is_active=is_active.lower() == "true")
        return queryset

    def perform_destroy(self, instance):
        if instance.form_templates.exists():
            raise ValidationError(
                "Não é permitido excluir uma categoria que possui checklists vinculados. Remova os checklists primeiro."
            )
        instance.delete()


class DynamicFormTemplateViewSet(viewsets.ModelViewSet):
    queryset = DynamicFormTemplate.objects.select_related("category").all()
    serializer_class = DynamicFormTemplateSerializer
    pagination_class = None
    permission_classes = [IsAdminOrSuperuser]

    def get_queryset(self):
        queryset = super().get_queryset()
        name = self.request.query_params.get("name")
        is_active = self.request.query_params.get("is_active")
        category = self.request.query_params.get("category")
        category_is_active = self.request.query_params.get("category_is_active")

        if name:
            queryset = queryset.filter(name__icontains=name)
        if is_active is not None:
            queryset = queryset.filter(is_active=is_active.lower() == "true")
        if category:
            queryset = queryset.filter(category_id=category)
        if category_is_active is not None:
            queryset = queryset.filter(
                category__is_active=category_is_active.lower() == "true"
            )
        return queryset

    def perform_update(self, serializer):
        instance = self.get_object()
        new_structure = serializer.validated_data.get("estrutura_json")
        new_name = serializer.validated_data.get("name", instance.name)

        if new_structure and instance.estrutura_json != new_structure and instance.is_used:
            from django.db.models import Max
            max_versao = DynamicFormTemplate.objects.filter(name=new_name).aggregate(Max('versao'))['versao__max'] or 0

            DynamicFormTemplate.objects.create(
                category=instance.category,
                name=new_name,
                description=serializer.validated_data.get("description", instance.description),
                estrutura_json=new_structure,
                versao=max_versao + 1,
                is_active=True,
            )
        else:
            serializer.save()

    def perform_destroy(self, instance):
        if instance.is_used:
            raise ValidationError(
                "Não é permitido excluir um formulário que já possui registros vinculados. Inative-o em vez disso."
            )
        instance.delete()

    @extend_schema(
        summary="Duplicar checklist",
        description="Cria uma cópia do checklist/template informado.",
        responses={201: DynamicFormTemplateSerializer},
    )
    @action(detail=True, methods=["post"])
    def duplicate(self, request, pk=None):
        template = self.get_object()
        new_template = DynamicFormTemplate.objects.create(
            category=template.category,
            name=f"{template.name} (Cópia)",
            description=template.description,
            estrutura_json=template.estrutura_json,
            versao=1,
            is_active=template.is_active,
        )
        serializer = self.get_serializer(new_template)
        return Response(serializer.data, status=status.HTTP_201_CREATED)
