from django.contrib import admin

from apps.operations.models import Operation, OperationMember, OperationApprovalPermission, Team, Suspect


@admin.register(Operation)
class OperationAdmin(admin.ModelAdmin):
    list_display = ["name", "date", "address", "is_closed", "created_at"]
    list_filter = ["is_closed", "date"]
    search_fields = ["name", "address"]


@admin.register(OperationMember)
class OperationMemberAdmin(admin.ModelAdmin):
    list_display = ["operation", "user", "created_at"]
    list_filter = ["operation"]
    search_fields = ["operation__name", "user__username", "user__first_name", "user__last_name"]


@admin.register(Team)
class TeamAdmin(admin.ModelAdmin):
    list_display = ["name", "operation", "created_at"]
    list_filter = ["operation"]
    search_fields = ["name", "operation__name"]


@admin.register(Suspect)
class SuspectAdmin(admin.ModelAdmin):
    list_display = ["name", "operation", "team", "type", "cpf", "created_at"]
    list_filter = ["operation", "type", "team"]
    search_fields = ["name", "nickname", "cpf", "operation__name"]
    verbose_name = "Suspeito (Operacional)"
    verbose_name_plural = "Suspeitos (Operacional)"


@admin.register(OperationApprovalPermission)
class OperationApprovalPermissionAdmin(admin.ModelAdmin):
    list_display = ["operation", "user", "granted_by", "granted_at"]
    list_filter = ["operation"]
    search_fields = ["operation__name", "user__username", "user__first_name", "user__last_name"]
