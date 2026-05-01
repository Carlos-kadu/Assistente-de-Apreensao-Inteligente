from django.conf import settings
from django.db import models
from django.utils import timezone
from django.utils.translation import gettext_lazy as _

from apps.catalog.models import ObjectCategory, DynamicFormTemplate
from apps.operations.models import Operation, Suspect


class SeizureStatus(models.TextChoices):
    DRAFT = "DRAFT", _("Rascunho")
    REVIEW = "REVIEW", _("Em revisão")
    CLOSED = "CLOSED", _("Encerrado")


class SeizureRecord(models.Model):
    operation = models.ForeignKey(
        Operation, on_delete=models.CASCADE, related_name="seizure_records", verbose_name=_("Operação")
    )
    suspect = models.ForeignKey(
        Suspect,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name="seizure_records",
        verbose_name=_("Suspeito"),
    )
    category = models.ForeignKey(
        ObjectCategory, on_delete=models.PROTECT, related_name="seizure_records", verbose_name=_("Categoria")
    )
    form_template = models.ForeignKey(
        DynamicFormTemplate,
        on_delete=models.PROTECT,
        null=True,
        blank=True,
        related_name="seizure_records",
        verbose_name=_("Modelo de Formulário"),
    )
    title = models.CharField(max_length=180, verbose_name=_("Título"))
    location_address = models.CharField(max_length=255, blank=True, verbose_name=_("Endereço do Local"))
    event_date = models.DateField(default=timezone.localdate, verbose_name=_("Data do Evento"))
    status = models.CharField(
        max_length=20, choices=SeizureStatus.choices, default=SeizureStatus.DRAFT, verbose_name=_("Status")
    )
    narrative = models.TextField(blank=True, verbose_name=_("Narrativa"))
    respostas_json = models.JSONField(default=dict, blank=True, verbose_name=_("Respostas JSON"))
    duplicate_of = models.ForeignKey(
        "self",
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name="duplicates",
        verbose_name=_("Cópia de"),
    )
    created_by = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name="created_seizure_records",
        verbose_name=_("Criado por"),
    )
    updated_by = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name="updated_seizure_records",
        verbose_name=_("Atualizado por"),
    )
    closed_at = models.DateTimeField(null=True, blank=True, verbose_name=_("Encerrado em"))
    locked_at = models.DateTimeField(null=True, blank=True, verbose_name=_("Bloqueado em"))
    created_at = models.DateTimeField(auto_now_add=True, verbose_name=_("Criado em"))
    updated_at = models.DateTimeField(auto_now=True, verbose_name=_("Atualizado em"))

    class Meta:
        verbose_name = _("Auto de Apreensão")
        verbose_name_plural = _("Autos de Apreensão")
        ordering = ["-event_date", "-id"]

    def __str__(self) -> str:
        return self.title

    def is_locked(self) -> bool:
        return self.status == SeizureStatus.CLOSED or self.operation.is_closed

    def close(self) -> None:
        self.status = SeizureStatus.CLOSED
        self.closed_at = self.closed_at or timezone.now()
        self.locked_at = self.locked_at or timezone.now()
        self.save(update_fields=["status", "closed_at", "locked_at", "updated_at"])


class SeizedItem(models.Model):
    seizure_record = models.ForeignKey(
        SeizureRecord, on_delete=models.CASCADE, related_name="items", verbose_name=_("Auto de Apreensão")
    )
    category = models.ForeignKey(
        ObjectCategory, on_delete=models.PROTECT, related_name="seized_items", verbose_name=_("Categoria")
    )
    name = models.CharField(max_length=180, verbose_name=_("Nome"))
    quantity = models.PositiveIntegerField(default=1, verbose_name=_("Quantidade"))
    dynamic_data = models.JSONField(default=dict, blank=True, verbose_name=_("Dados Dinâmicos"))
    analysis_data = models.JSONField(default=dict, blank=True, verbose_name=_("Dados de Análise"))
    created_at = models.DateTimeField(auto_now_add=True, verbose_name=_("Criado em"))
    updated_at = models.DateTimeField(auto_now=True, verbose_name=_("Atualizado em"))

    class Meta:
        verbose_name = _("Item Apreendido")
        verbose_name_plural = _("Itens Apreendidos")
        ordering = ["name", "id"]

    def __str__(self) -> str:
        return self.name


class SeizureAttachment(models.Model):
    seizure_record = models.ForeignKey(
        SeizureRecord, on_delete=models.CASCADE, related_name="attachments", verbose_name=_("Auto de Apreensão")
    )
    file = models.ImageField(upload_to="seizures/attachments/", verbose_name=_("Arquivo"))
    description = models.CharField(max_length=180, blank=True, verbose_name=_("Descrição"))
    analysis_data = models.JSONField(default=dict, blank=True, verbose_name=_("Dados de Análise"))
    sort_order = models.PositiveIntegerField(default=0, verbose_name=_("Ordem"))
    created_at = models.DateTimeField(auto_now_add=True, verbose_name=_("Criado em"))

    class Meta:
        verbose_name = _("Anexo de Apreensão")
        verbose_name_plural = _("Anexos de Apreensão")
        ordering = ["sort_order", "id"]

    def __str__(self) -> str:
        return self.description or self.file.name
