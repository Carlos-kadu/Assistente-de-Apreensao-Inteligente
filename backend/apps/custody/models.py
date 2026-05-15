from django.conf import settings
from django.db import models
from django.utils import timezone
from django.utils.translation import gettext_lazy as _

from apps.catalog.models import DynamicFormTemplate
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
    status = models.CharField(
        max_length=20, choices=SeizureStatus.choices, default=SeizureStatus.DRAFT, verbose_name=_("Status")
    )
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
    document_number = models.CharField(max_length=120, blank=True, null=True, verbose_name=_("Numero do Documento"))
    process_number = models.CharField(max_length=120, blank=True, null=True, verbose_name=_("Numero do Processo"))
    protocol_number = models.CharField(max_length=120, blank=True, null=True, verbose_name=_("Numero do Protocolo"))
    warrant_number = models.CharField(max_length=120, blank=True, null=True, verbose_name=_("Numero do Mandado"))
    issuing_court = models.CharField(max_length=180, blank=True, null=True, verbose_name=_("Vara Emissora"))
    judge_name = models.CharField(max_length=180, blank=True, null=True, verbose_name=_("Nome do Juiz"))

    diligence_date = models.DateField(blank=True, null=True, verbose_name=_("Data da Diligencia"))
    diligence_city = models.CharField(max_length=100, blank=True, null=True, verbose_name=_("Cidade da Diligencia"))
    diligence_address_text = models.TextField(blank=True, null=True, verbose_name=_("Endereco da Diligencia"))
    linked_person_text = models.TextField(blank=True, null=True, verbose_name=_("Pessoa/Empresa Vinculada"))

    authority_user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name="authority_seizure_records",
        verbose_name=_("Autoridade Policial"),
    )
    authority_name_text = models.CharField(max_length=180, blank=True, null=True, verbose_name=_("Nome da Autoridade"))
    authority_registration_text = models.CharField(
        max_length=50,
        blank=True,
        null=True,
        verbose_name=_("Matricula da Autoridade"),
    )
    team_name_text = models.CharField(max_length=120, blank=True, null=True, verbose_name=_("Equipe Impressa"))

    forced_entry_required = models.BooleanField(null=True, blank=True, verbose_name=_("Necessidade de Arrombamento"))
    forced_entry_notes = models.TextField(blank=True, null=True, verbose_name=_("Observacoes Arrombamento"))
    force_against_property_required = models.BooleanField(
        null=True, blank=True, verbose_name=_("Necessidade de Forca Contra Coisas")
    )
    force_against_property_notes = models.TextField(
        blank=True,
        null=True,
        verbose_name=_("Observacoes Forca Contra Coisas"),
    )
    resident_absent = models.BooleanField(null=True, blank=True, verbose_name=_("Morador Ausente"))
    resident_absent_notes = models.TextField(blank=True, null=True, verbose_name=_("Observacoes Morador Ausente"))
    complementary_notes = models.TextField(blank=True, null=True, verbose_name=_("Observacoes Complementares"))

    resident_present = models.BooleanField(null=True, blank=True, verbose_name=_("Morador Presente"))
    resident_name = models.CharField(max_length=180, blank=True, null=True, verbose_name=_("Nome do Morador"))
    resident_cpf = models.CharField(max_length=20, blank=True, null=True, verbose_name=_("CPF do Morador"))
    resident_rg = models.CharField(max_length=20, blank=True, null=True, verbose_name=_("RG do Morador"))
    resident_parent_1 = models.CharField(max_length=180, blank=True, null=True, verbose_name=_("Filiacao 1 do Morador"))
    resident_parent_2 = models.CharField(max_length=180, blank=True, null=True, verbose_name=_("Filiacao 2 do Morador"))
    resident_phone = models.CharField(max_length=30, blank=True, null=True, verbose_name=_("Telefone do Morador"))
    officers_json = models.JSONField(default=list, blank=True, verbose_name=_("Policiais Participantes"))
    witnesses_json = models.JSONField(default=list, blank=True, verbose_name=_("Testemunhas"))
    absent_resident_witness_json = models.JSONField(
        default=dict,
        blank=True,
        verbose_name=_("Testemunha Morador Ausente"),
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
        return f"Auto {self.id} - {target}"

    def is_locked(self) -> bool:
        return self.status in {SeizureStatus.REVIEW, SeizureStatus.CLOSED} or self.operation.is_closed

    def close(self) -> None:
        self.status = SeizureStatus.CLOSED
        self.closed_at = self.closed_at or timezone.now()
        self.save(update_fields=["status", "closed_at", "updated_at"])

    def missing_required_pdf_fields(self) -> list[str]:
        # No momento não há obrigatoriedade fechada para os campos documentais.
        return []


class SeizureItem(models.Model):
    seizure_record = models.ForeignKey(
        SeizureRecord,
        on_delete=models.CASCADE,
        related_name="items",
        verbose_name=_("Auto de Apreensão"),
    )
    form_template = models.ForeignKey(
        DynamicFormTemplate,
        on_delete=models.PROTECT,
        related_name="seizure_items",
        verbose_name=_("Modelo de Formulário"),
    )
    identifier = models.CharField(
        max_length=255,
        blank=True,
        null=True,
        verbose_name=_("Identificador/Etiqueta"),
        help_text=_("Número de série, IMEI, Placa ou outro ID único para reidentificação")
    )
    respostas_json = models.JSONField(default=dict, blank=True, verbose_name=_("Dados do Item (JSON)"))
    created_at = models.DateTimeField(auto_now_add=True, verbose_name=_("Criado em"))
    updated_at = models.DateTimeField(auto_now=True, verbose_name=_("Atualizado em"))

    class Meta:
        verbose_name = _("Item do Auto")
        verbose_name_plural = _("Itens do Auto")
        ordering = ["id"]

    def __str__(self) -> str:
        return f"Item {self.id} - {self.identifier or self.form_template.name}"


class SeizureItemAttachment(models.Model):
    item = models.ForeignKey(
        SeizureItem,
        on_delete=models.CASCADE,
        related_name="attachments",
        verbose_name=_("Item"),
    )
    file = models.FileField(upload_to="seizure_items/%Y/%m/%d/", verbose_name=_("Arquivo"))
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        verbose_name = _("Anexo do Item")
        verbose_name_plural = _("Anexos do Item")
