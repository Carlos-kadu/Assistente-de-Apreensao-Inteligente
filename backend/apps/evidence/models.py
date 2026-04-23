from django.db import models


class EvidenceCategory(models.TextChoices):
    FIREARM = "FIREARM", "Arma de Fogo"
    PHONE = "PHONE", "Celular"
    NARCOTIC = "NARCOTIC", "Entorpecente"
    VEHICLE = "VEHICLE", "Veiculo"
    DOCUMENT = "DOCUMENT", "Documento"
    OTHER = "OTHER", "Outro"


class EvidenceCondition(models.TextChoices):
    NEW = "NEW", "Novo"
    USED = "USED", "Usado"
    DAMAGED = "DAMAGED", "Danificado/Avariado"


class EvidenceRecord(models.Model):
    category = models.CharField(max_length=20, choices=EvidenceCategory.choices)
    brand = models.CharField(max_length=120, blank=True)
    model_name = models.CharField(max_length=120, blank=True)
    serial_number = models.CharField(max_length=120, blank=True)
    imei = models.CharField(max_length=30, blank=True)
    license_plate = models.CharField(max_length=20, blank=True)
    condition = models.CharField(max_length=20, choices=EvidenceCondition.choices, default=EvidenceCondition.USED)
    responsible_team = models.CharField(max_length=120)
    narrative = models.TextField(blank=True)
    llm_raw_response = models.TextField(blank=True)
    captured_at = models.DateTimeField(auto_now_add=True)

    def __str__(self) -> str:
        return f"{self.category} - {self.brand} {self.model_name}".strip()
