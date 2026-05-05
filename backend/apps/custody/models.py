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
        verbose_name=_("Suspeito/Alvo"),
    )
    form_template = models.ForeignKey(
        DynamicFormTemplate,
        on_delete=models.PROTECT,
        related_name="seizure_records",
        verbose_name=_("Modelo de Formulário"),
    )
    status = models.CharField(
        max_length=20, choices=SeizureStatus.choices, default=SeizureStatus.DRAFT, verbose_name=_("Status")
    )
    respostas_json = models.JSONField(default=dict, blank=True, verbose_name=_("Dados do Auto (JSON)"))

    created_by = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name="created_seizure_records",
        verbose_name=_("Relator"),
    )
    approved_by = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name="approved_seizure_records",
        verbose_name=_("Aprovador"),
    )

    closed_at = models.DateTimeField(null=True, blank=True, verbose_name=_("Encerrado em"))
    created_at = models.DateTimeField(auto_now_add=True, verbose_name=_("Criado em"))
    updated_at = models.DateTimeField(auto_now=True, verbose_name=_("Atualizado em"))

    class Meta:
        verbose_name = _("Auto de Apreensão")
        verbose_name_plural = _("Autos de Apreensão")
        ordering = ["-created_at", "-id"]

    def __str__(self) -> str:
        target = self.suspect.name if self.suspect else "Sem Alvo"
        return f"Auto {self.id} - {target} ({self.form_template.name})"

    def is_locked(self) -> bool:
        return self.status == SeizureStatus.CLOSED or self.operation.is_closed

    def close(self) -> None:
        self.status = SeizureStatus.CLOSED
        self.closed_at = self.closed_at or timezone.now()
        self.save(update_fields=["status", "closed_at", "updated_at"])
