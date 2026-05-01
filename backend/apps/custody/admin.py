from django.contrib import admin
from django.utils.translation import gettext_lazy as _
from apps.custody.models import SeizureAttachment, SeizureRecord, SeizedItem


class SeizedItemInline(admin.TabularInline):
    model = SeizedItem
    extra = 0
    verbose_name = _("Item Apreendido")
    verbose_name_plural = _("Itens Apreendidos")


class SeizureAttachmentInline(admin.TabularInline):
    model = SeizureAttachment
    extra = 0
    verbose_name = _("Anexo de Apreensão")
    verbose_name_plural = _("Anexos de Apreensão")


@admin.register(SeizureRecord)
class SeizureRecordAdmin(admin.ModelAdmin):
    list_display = ["title", "operation", "category", "status", "event_date", "created_at"]
    list_filter = ["status", "category", "event_date", "operation"]
    search_fields = ["title", "operation__name", "suspect__name"]
    inlines = [SeizedItemInline, SeizureAttachmentInline]
    verbose_name = _("Auto de Apreensão")
    verbose_name_plural = _("Autos de Apreensão")


@admin.register(SeizedItem)
class SeizedItemAdmin(admin.ModelAdmin):
    list_display = ["name", "seizure_record", "category", "quantity", "created_at"]
    search_fields = ["name", "seizure_record__title"]
    verbose_name = _("Item Apreendido")
    verbose_name_plural = _("Itens Apreendidos")


@admin.register(SeizureAttachment)
class SeizureAttachmentAdmin(admin.ModelAdmin):
    list_display = ["seizure_record", "description", "sort_order", "created_at"]
    search_fields = ["seizure_record__title", "description"]
    verbose_name = _("Anexo de Apreensão")
    verbose_name_plural = _("Anexos de Apreensão")
