from rest_framework import serializers
from apps.catalog.models import DynamicFormTemplate, ObjectCategory

class ObjectCategorySerializer(serializers.ModelSerializer):
    class Meta:
        model = ObjectCategory
        fields = "__all__"
        read_only_fields = ["id", "created_at", "updated_at"]

class DynamicFormTemplateSerializer(serializers.ModelSerializer):
    category_name = serializers.CharField(source="category.name", read_only=True)

    class Meta:
        model = DynamicFormTemplate
        fields = [
            "id",
            "category",
            "category_name",
            "name",
            "description",
            "estrutura_json",
            "versao",
            "is_default",
            "is_active",
            "is_used",
            "created_at",
            "updated_at",
        ]
        read_only_fields = ["id", "versao", "is_used", "created_at", "updated_at", "category_name"]

    def validate_estrutura_json(self, value):
        if not value:
            raise serializers.ValidationError("A estrutura do formulário não pode estar vazia.")
        if not value.get("sections"):
            raise serializers.ValidationError("O formulário deve possuir ao menos uma seção.")
        return value
