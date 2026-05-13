from django.conf import settings
from django.db import models
from django.utils import timezone
from django.utils.translation import gettext_lazy as _


class Operation(models.Model):
    name = models.CharField(max_length=180, verbose_name=_("Nome"))
    date = models.DateField(verbose_name=_("Data"))
    description = models.TextField(blank=True, null=True, verbose_name=_("Descrição"))

    # Endereço Detalhado
    cep = models.CharField(max_length=9, blank=True, null=True, verbose_name=_("CEP"))
    state = models.CharField(max_length=2, blank=True, null=True, verbose_name=_("UF"))
    city = models.CharField(max_length=100, blank=True, null=True, verbose_name=_("Cidade"))
    neighborhood = models.CharField(max_length=100, blank=True, null=True, verbose_name=_("Bairro"))
    street = models.CharField(max_length=200, blank=True, null=True, verbose_name=_("Logradouro"))
    number = models.CharField(max_length=20, blank=True, null=True, verbose_name=_("Número"))
    complement = models.CharField(max_length=200, blank=True, null=True, verbose_name=_("Complemento"))

    address = models.CharField(max_length=255, blank=True, null=True, verbose_name=_("Endereço Completo"))

    latitude = models.DecimalField(max_digits=12, decimal_places=9, null=True, blank=True, verbose_name=_("Latitude"))
    longitude = models.DecimalField(max_digits=12, decimal_places=9, null=True, blank=True, verbose_name=_("Longitude"))
    is_closed = models.BooleanField(default=False, verbose_name=_("Encerrada"))
    closed_at = models.DateTimeField(null=True, blank=True, verbose_name=_("Encerrada em"))
    created_at = models.DateTimeField(auto_now_add=True, verbose_name=_("Criada em"))
    updated_at = models.DateTimeField(auto_now=True, verbose_name=_("Atualizada em"))

    class Meta:
        verbose_name = _("Operação")
        verbose_name_plural = _("Operações")
        ordering = ["-date", "-id"]

    def __str__(self) -> str:
        return self.name

    def close(self) -> None:
        self.is_closed = True
        self.closed_at = self.closed_at or timezone.now()
        self.save(update_fields=["is_closed", "closed_at", "updated_at"])

    def reopen(self) -> None:
        self.is_closed = False
        self.closed_at = None
        self.save(update_fields=["is_closed", "closed_at", "updated_at"])


class Team(models.Model):
    operation = models.ForeignKey(
        Operation, on_delete=models.CASCADE, related_name="teams", verbose_name=_("Operação")
    )
    name = models.CharField(max_length=100, verbose_name=_("Nome"))
    description = models.TextField(blank=True, null=True, verbose_name=_("Descrição"))
    created_at = models.DateTimeField(auto_now_add=True, verbose_name=_("Criada em"))

    class Meta:
        verbose_name = _("Equipe")
        verbose_name_plural = _("Equipes")
        ordering = ["name"]

    def __str__(self) -> str:
        return f"{self.name} ({self.operation.name})"


class SuspectType(models.TextChoices):
    PERSON = "PERSON", _("Pessoa Física")
    COMPANY = "COMPANY", _("Pessoa Jurídica")


class Suspect(models.Model):
    operation = models.ForeignKey(
        Operation, on_delete=models.CASCADE, related_name="operation_suspects", verbose_name=_("Operação")
    )
    team = models.ForeignKey(
        Team, on_delete=models.SET_NULL, null=True, blank=True, related_name="suspects", verbose_name=_("Equipe")
    )
    type = models.CharField(
        max_length=10, choices=SuspectType.choices, default=SuspectType.PERSON, verbose_name=_("Tipo")
    )
    name = models.CharField(max_length=200, verbose_name=_("Nome"))
    nickname = models.CharField(max_length=100, blank=True, null=True, verbose_name=_("Apelido/Nome Fantasia"))
    cpf = models.CharField(max_length=20, blank=True, null=True, verbose_name=_("CPF/CNPJ"))
    cep = models.CharField(max_length=9, blank=True, null=True, verbose_name=_("CEP"))
    state = models.CharField(max_length=2, blank=True, null=True, verbose_name=_("UF"))
    city = models.CharField(max_length=100, blank=True, null=True, verbose_name=_("Cidade"))
    neighborhood = models.CharField(max_length=100, blank=True, null=True, verbose_name=_("Bairro"))
    street = models.CharField(max_length=200, blank=True, null=True, verbose_name=_("Logradouro"))
    number = models.CharField(max_length=20, blank=True, null=True, verbose_name=_("Número"))
    complement = models.CharField(max_length=200, blank=True, null=True, verbose_name=_("Complemento"))
    latitude = models.DecimalField(max_digits=12, decimal_places=9, null=True, blank=True, verbose_name=_("Latitude"))
    longitude = models.DecimalField(max_digits=12, decimal_places=9, null=True, blank=True, verbose_name=_("Longitude"))
    notes = models.TextField(blank=True, null=True, verbose_name=_("Observações"))
    created_at = models.DateTimeField(auto_now_add=True, verbose_name=_("Criado em"))

    class Meta:
        verbose_name = _("Suspeito/Alvo")
        verbose_name_plural = _("Suspeitos/Alvos")
        ordering = ["name"]

    def __str__(self) -> str:
        return self.name


class OperationMember(models.Model):
    operation = models.ForeignKey(
        Operation, on_delete=models.CASCADE, related_name="members", verbose_name=_("Operação")
    )
    team = models.ForeignKey(
        Team, on_delete=models.CASCADE, related_name="members", verbose_name=_("Equipe")
    )
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name="operation_memberships",
        verbose_name=_("Usuário"),
    )
    created_at = models.DateTimeField(auto_now_add=True, verbose_name=_("Criado em"))

    class Meta:
        verbose_name = _("Membro da Operação")
        verbose_name_plural = _("Membros das Operações")
        unique_together = [("operation", "user")]
        ordering = ["operation_id", "user_id"]

    def __str__(self) -> str:
        return f"{self.user} - {self.operation.name}"


class OperationApprovalPermission(models.Model):
    operation = models.ForeignKey(
        Operation, on_delete=models.CASCADE, related_name="approval_permissions", verbose_name=_("Operação")
    )
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name="operation_approval_permissions",
        verbose_name=_("Usuário"),
    )
    granted_by = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name="granted_operation_approval_permissions",
        verbose_name=_("Concedido por"),
    )
    granted_at = models.DateTimeField(auto_now_add=True, verbose_name=_("Concedido em"))

    class Meta:
        verbose_name = _("Permissão de Aprovação de Auto")
        verbose_name_plural = _("Permissões de Aprovação de Auto")
        unique_together = [("operation", "user")]
        ordering = ["operation_id", "user_id"]

    def __str__(self) -> str:
        return f"{self.user} pode aprovar autos da operação {self.operation.name}"
