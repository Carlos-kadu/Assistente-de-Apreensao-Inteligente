from django.contrib import admin

from apps.custody.models import SeizureAttachment, SeizureRecord, SeizedItem, Suspect


@admin.register(Suspect)
class SuspectAdmin(admin.ModelAdmin):
    list_display = ["full_name", "operation", "apprehension_address", "created_at"]
    search_fields = ["full_name", "document_number", "apprehension_address", "operation__name"]


class SeizedItemInline(admin.TabularInline):
    model = SeizedItem
    extra = 0


class SeizureAttachmentInline(admin.TabularInline):
    model = SeizureAttachment
    extra = 0


@admin.register(SeizureRecord)
class SeizureRecordAdmin(admin.ModelAdmin):
    list_display = ["title", "operation", "category", "status", "event_date", "created_at"]
    list_filter = ["status", "category", "event_date"]
    search_fields = ["title", "operation__name", "suspect__full_name"]
    inlines = [SeizedItemInline, SeizureAttachmentInline]


@admin.register(SeizedItem)
class SeizedItemAdmin(admin.ModelAdmin):
    list_display = ["name", "seizure_record", "category", "quantity", "created_at"]
    search_fields = ["name", "seizure_record__title"]


@admin.register(SeizureAttachment)
class SeizureAttachmentAdmin(admin.ModelAdmin):
    list_display = ["seizure_record", "description", "sort_order", "created_at"]
    search_fields = ["seizure_record__title", "description"]
