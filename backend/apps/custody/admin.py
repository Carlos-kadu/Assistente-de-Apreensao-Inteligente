from django.contrib import admin
from django.utils.translation import gettext_lazy as _
from apps.custody.models import SeizureItem, SeizureRecord


@admin.register(SeizureRecord)
class SeizureRecordAdmin(admin.ModelAdmin):
    list_display = ["id", "operation", "suspect", "status", "created_by", "created_at"]
    list_filter = ["status", "operation", "created_at"]
    search_fields = ["id", "operation__name", "suspect__name"]
    verbose_name = _("Auto de Apreensão")
    verbose_name_plural = _("Autos de Apreensão")


@admin.register(SeizureItem)
class SeizureItemAdmin(admin.ModelAdmin):
    list_display = ["id", "seizure_record", "form_template", "created_at"]
    list_filter = ["form_template", "created_at"]
    search_fields = ["id", "seizure_record__id", "form_template__name"]
    verbose_name = _("Item do Auto")
    verbose_name_plural = _("Itens do Auto")
