from django.contrib import admin

from apps.documents.models import GeneratedDocument


@admin.register(GeneratedDocument)
class GeneratedDocumentAdmin(admin.ModelAdmin):
    list_display = ["seizure_record", "template_name", "generated_by", "generated_at"]
    search_fields = ["seizure_record__title", "template_name"]
