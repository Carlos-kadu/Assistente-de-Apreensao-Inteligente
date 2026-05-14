from rest_framework import viewsets, status
from rest_framework.decorators import action
from rest_framework.response import Response
from rest_framework.exceptions import ValidationError

from apps.catalog.models import DynamicFormTemplate, ObjectCategory
from apps.catalog.serializers import DynamicFormTemplateSerializer, ObjectCategorySerializer


class ObjectCategoryViewSet(viewsets.ModelViewSet):
    queryset = ObjectCategory.objects.all()
    serializer_class = ObjectCategorySerializer
    pagination_class = None

    def get_queryset(self):
        queryset = super().get_queryset()
        name = self.request.query_params.get("name")
        is_active = self.request.query_params.get("is_active")

        if name:
            queryset = queryset.filter(name__icontains=name)
        if is_active is not None:
            queryset = queryset.filter(is_active=is_active.lower() == "true")
        return queryset


class DynamicFormTemplateViewSet(viewsets.ModelViewSet):
    queryset = DynamicFormTemplate.objects.select_related("category").all()
    serializer_class = DynamicFormTemplateSerializer
    pagination_class = None

    def get_queryset(self):
        queryset = super().get_queryset()
        name = self.request.query_params.get("name")
        is_active = self.request.query_params.get("is_active")
        category = self.request.query_params.get("category")

        if name:
            queryset = queryset.filter(name__icontains=name)
        if is_active is not None:
            queryset = queryset.filter(is_active=is_active.lower() == "true")
        if category:
            queryset = queryset.filter(category_id=category)
        return queryset

    def perform_update(self, serializer):
        instance = self.get_object()
        new_structure = serializer.validated_data.get("estrutura_json")
        new_name = serializer.validated_data.get("name", instance.name)

        # Se mudou a estrutura e já tem registros usando este formulário, cria nova versão
        if new_structure and instance.estrutura_json != new_structure and instance.is_used:
            # Busca a maior versão existente para checklists com este nome
            from django.db.models import Max
            max_versao = DynamicFormTemplate.objects.filter(name=new_name).aggregate(Max('versao'))['versao__max'] or 0

            # Cria nova versão
            DynamicFormTemplate.objects.create(
                category=instance.category,
                name=new_name,
                description=serializer.validated_data.get("description", instance.description),
                estrutura_json=new_structure,
                versao=max_versao + 1,
                is_default=serializer.validated_data.get("is_default", instance.is_default),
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

    @action(detail=True, methods=["post"])
    def duplicate(self, request, pk=None):
        template = self.get_object()
        new_template = DynamicFormTemplate.objects.create(
            category=template.category,
            name=f"{template.name} (Cópia)",
            description=template.description,
            estrutura_json=template.estrutura_json,
            versao=1,
            is_default=False,
            is_active=template.is_active,
        )
        serializer = self.get_serializer(new_template)
        return Response(serializer.data, status=status.HTTP_201_CREATED)
