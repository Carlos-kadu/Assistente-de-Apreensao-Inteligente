from django.contrib import admin

from apps.operations.models import Operation, OperationMember


@admin.register(Operation)
class OperationAdmin(admin.ModelAdmin):
    list_display = ["name", "date", "address", "is_closed", "created_at"]
    list_filter = ["is_closed", "date"]
    search_fields = ["name", "address"]


@admin.register(OperationMember)
class OperationMemberAdmin(admin.ModelAdmin):
    list_display = ["operation", "user", "role", "is_primary", "created_at"]
    list_filter = ["role", "is_primary"]
    search_fields = ["operation__name", "user__username", "user__first_name", "user__last_name"]
