from rest_framework import serializers

from apps.documents.models import GeneratedDocument


class GeneratedDocumentSerializer(serializers.ModelSerializer):
    class Meta:
        model = GeneratedDocument
        fields = "__all__"
        read_only_fields = ["id", "generated_at"]
