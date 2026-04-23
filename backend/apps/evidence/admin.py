from django.contrib import admin

from apps.evidence.models import EvidenceRecord


@admin.register(EvidenceRecord)
class EvidenceRecordAdmin(admin.ModelAdmin):
    list_display = ("id", "category", "brand", "model_name", "responsible_team", "captured_at")
    search_fields = ("brand", "model_name", "serial_number", "imei", "license_plate")
    list_filter = ("category", "condition")
