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
        fields = "__all__"
        read_only_fields = ["id", "created_at", "updated_at", "category_name"]
