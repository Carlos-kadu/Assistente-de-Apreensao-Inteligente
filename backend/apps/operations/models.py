from django.conf import settings
from django.db import models
from django.utils import timezone


class OperationRole(models.TextChoices):
    DELEGATE = "DELEGATE", "Delegado"
    AGENT = "AGENT", "Agente"


class Operation(models.Model):
    name = models.CharField(max_length=180)
    date = models.DateField()
    description = models.TextField(blank=True, null=True)

    # Detailed Address
    cep = models.CharField(max_length=9, blank=True, null=True)
    state = models.CharField(max_length=2, blank=True, null=True)  # UF
    city = models.CharField(max_length=100, blank=True, null=True)
    neighborhood = models.CharField(max_length=100, blank=True, null=True)
    street = models.CharField(max_length=200, blank=True, null=True)
    number = models.CharField(max_length=20, blank=True, null=True)
    complement = models.CharField(max_length=200, blank=True, null=True)

    # Legacy/Full address field (optional, can be kept for compatibility or removed)
    address = models.CharField(max_length=255, blank=True, null=True)

    latitude = models.DecimalField(max_digits=12, decimal_places=9, null=True, blank=True)
    longitude = models.DecimalField(max_digits=12, decimal_places=9, null=True, blank=True)
    is_closed = models.BooleanField(default=False)
    closed_at = models.DateTimeField(null=True, blank=True)
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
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
    operation = models.ForeignKey(Operation, on_delete=models.CASCADE, related_name="teams")
    name = models.CharField(max_length=100)
    description = models.TextField(blank=True, null=True)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ["name"]

    def __str__(self) -> str:
        return f"{self.name} ({self.operation.name})"


class SuspectType(models.TextChoices):
    PERSON = "PERSON", "Pessoa Física"
    COMPANY = "COMPANY", "Pessoa Jurídica"


class Suspect(models.Model):
    operation = models.ForeignKey(Operation, on_delete=models.CASCADE, related_name="operation_suspects")
    team = models.ForeignKey(Team, on_delete=models.SET_NULL, null=True, blank=True, related_name="suspects")
    type = models.CharField(max_length=10, choices=SuspectType.choices, default=SuspectType.PERSON)
    name = models.CharField(max_length=200)
    nickname = models.CharField(max_length=100, blank=True, null=True)
    cpf = models.CharField(max_length=20, blank=True, null=True, verbose_name="CPF/CNPJ")
    latitude = models.DecimalField(max_digits=12, decimal_places=9, null=True, blank=True)
    longitude = models.DecimalField(max_digits=12, decimal_places=9, null=True, blank=True)
    notes = models.TextField(blank=True, null=True)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ["name"]

    def __str__(self) -> str:
        return self.name


class OperationMember(models.Model):
    operation = models.ForeignKey(Operation, on_delete=models.CASCADE, related_name="members")
    team = models.ForeignKey(Team, on_delete=models.SET_NULL, null=True, blank=True, related_name="members")
    user = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name="operation_memberships")
    role = models.CharField(max_length=20, choices=OperationRole.choices)
    is_primary = models.BooleanField(default=False)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        unique_together = [("operation", "user")]
        ordering = ["operation_id", "user_id"]

    def __str__(self) -> str:
        return f"{self.user} - {self.get_role_display()}"
