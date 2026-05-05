from django.contrib import admin
from django.utils.translation import gettext_lazy as _
from apps.custody.models import SeizureRecord


@admin.register(SeizureRecord)
class SeizureRecordAdmin(admin.ModelAdmin):
    list_display = ["id", "operation", "suspect", "form_template", "status", "created_by", "created_at"]
    list_filter = ["status", "operation", "form_template", "created_at"]
    search_fields = ["id", "operation__name", "suspect__name", "form_template__name"]
    verbose_name = _("Auto de Apreensão")
    verbose_name_plural = _("Autos de Apreensão")
