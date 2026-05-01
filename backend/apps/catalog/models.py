from django.db import models
from django.utils.translation import gettext_lazy as _


class ObjectCategory(models.Model):
    name = models.CharField(max_length=120, verbose_name=_("Nome"))
    description = models.TextField(blank=True, verbose_name=_("Descrição"))
    is_default = models.BooleanField(default=False, verbose_name=_("Padrão"))
    is_active = models.BooleanField(default=True, verbose_name=_("Ativo"))
    created_at = models.DateTimeField(auto_now_add=True, verbose_name=_("Criado em"))
    updated_at = models.DateTimeField(auto_now=True, verbose_name=_("Atualizado em"))

    class Meta:
        verbose_name = _("Categoria de Objeto")
        verbose_name_plural = _("Categorias de Objetos")
        ordering = ["name"]

    def __str__(self) -> str:
        return self.name

    def save(self, *args, **kwargs):
        super().save(*args, **kwargs)


class DynamicFormTemplate(models.Model):
    category = models.ForeignKey(
        ObjectCategory,
        on_delete=models.CASCADE,
        related_name="form_templates",
        null=True,
        blank=True,
        verbose_name=_("Categoria"),
    )
    name = models.CharField(max_length=120, verbose_name=_("Nome"))
    description = models.TextField(blank=True, verbose_name=_("Descrição"))
    estrutura_json = models.JSONField(default=dict, verbose_name=_("Estrutura JSON"))
    versao = models.PositiveIntegerField(default=1, verbose_name=_("Versão"))
    is_default = models.BooleanField(default=False, verbose_name=_("Padrão"))
    is_base = models.BooleanField(default=False, verbose_name=_("Formulário Base"))
    is_active = models.BooleanField(default=True, verbose_name=_("Ativo"))
    created_at = models.DateTimeField(auto_now_add=True, verbose_name=_("Criado em"))
    updated_at = models.DateTimeField(auto_now=True, verbose_name=_("Atualizado em"))

    class Meta:
        verbose_name = _("Modelo de Formulário Dinâmico")
        verbose_name_plural = _("Modelos de Formulários Dinâmicos")
        ordering = ["name", "-versao"]

    def __str__(self) -> str:
        return f"{self.name} (v{self.versao})"

    def save(self, *args, **kwargs):
        if self.is_base:
            # Garante que apenas um formulário seja o base e esteja ativo
            DynamicFormTemplate.objects.filter(is_base=True).exclude(id=self.id).update(is_base=False)
        super().save(*args, **kwargs)

    @property
    def is_used(self):
        return self.seizure_records.exists()
