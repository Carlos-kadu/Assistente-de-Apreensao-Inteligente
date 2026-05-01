from django.contrib import admin
from django.utils.translation import gettext_lazy as _
from apps.catalog.models import DynamicFormTemplate, ObjectCategory


@admin.register(ObjectCategory)
class ObjectCategoryAdmin(admin.ModelAdmin):
    list_display = ["name", "is_default", "is_active", "created_at"]
    list_filter = ["is_default", "is_active"]
    search_fields = ["name"]
    verbose_name = _("Categoria de Objeto")
    verbose_name_plural = _("Categorias de Objetos")


@admin.register(DynamicFormTemplate)
class DynamicFormTemplateAdmin(admin.ModelAdmin):
    list_display = ["name", "versao", "category", "is_base", "is_default", "is_active", "created_at"]
    list_filter = ["is_base", "is_default", "is_active", "category", "versao"]
    search_fields = ["name", "category__name", "description"]
    verbose_name = _("Modelo de Formulário Dinâmico")
    verbose_name_plural = _("Modelos de Formulários Dinâmicos")
