from rest_framework import serializers

from apps.evidence.models import EvidenceRecord


class EvidenceRecordSerializer(serializers.ModelSerializer):
    class Meta:
        model = EvidenceRecord
        fields = "__all__"
        read_only_fields = ["id", "captured_at"]


class SuggestNarrativeInputSerializer(serializers.Serializer):
    category = serializers.CharField(max_length=20)
    brand = serializers.CharField(max_length=120, required=False, allow_blank=True)
    model_name = serializers.CharField(max_length=120, required=False, allow_blank=True)
    serial_number = serializers.CharField(max_length=120, required=False, allow_blank=True)
    imei = serializers.CharField(max_length=30, required=False, allow_blank=True)
    license_plate = serializers.CharField(max_length=20, required=False, allow_blank=True)
    condition = serializers.CharField(max_length=20, required=False, allow_blank=True)
    notes = serializers.CharField(required=False, allow_blank=True)


class AnalyzeImageInputSerializer(serializers.Serializer):
    image = serializers.ImageField()
