from django.conf import settings
from django.db import models
from django.utils import timezone

from apps.catalog.models import ObjectCategory
from apps.operations.models import Operation


class SeizureStatus(models.TextChoices):
    DRAFT = "DRAFT", "Rascunho"
    REVIEW = "REVIEW", "Em revisao"
    CLOSED = "CLOSED", "Encerrado"


class Suspect(models.Model):
    operation = models.ForeignKey(Operation, on_delete=models.CASCADE, related_name="suspects")
    full_name = models.CharField(max_length=180)
    nickname = models.CharField(max_length=120, blank=True)
    document_number = models.CharField(max_length=40, blank=True)
    apprehension_address = models.CharField(max_length=255)
    notes = models.TextField(blank=True)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ["full_name", "id"]

    def __str__(self) -> str:
        return self.full_name


class SeizureRecord(models.Model):
    operation = models.ForeignKey(Operation, on_delete=models.CASCADE, related_name="seizure_records")
    suspect = models.ForeignKey(Suspect, on_delete=models.SET_NULL, null=True, blank=True, related_name="seizure_records")
    category = models.ForeignKey(ObjectCategory, on_delete=models.PROTECT, related_name="seizure_records")
    title = models.CharField(max_length=180)
    location_address = models.CharField(max_length=255, blank=True)
    event_date = models.DateField(default=timezone.localdate)
    status = models.CharField(max_length=20, choices=SeizureStatus.choices, default=SeizureStatus.DRAFT)
    narrative = models.TextField(blank=True)
    dynamic_fields = models.JSONField(default=dict, blank=True)
    duplicate_of = models.ForeignKey("self", on_delete=models.SET_NULL, null=True, blank=True, related_name="duplicates")
    created_by = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.SET_NULL, null=True, blank=True, related_name="created_seizure_records")
    updated_by = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.SET_NULL, null=True, blank=True, related_name="updated_seizure_records")
    closed_at = models.DateTimeField(null=True, blank=True)
    locked_at = models.DateTimeField(null=True, blank=True)
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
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
    seizure_record = models.ForeignKey(SeizureRecord, on_delete=models.CASCADE, related_name="items")
    category = models.ForeignKey(ObjectCategory, on_delete=models.PROTECT, related_name="seized_items")
    name = models.CharField(max_length=180)
    quantity = models.PositiveIntegerField(default=1)
    dynamic_data = models.JSONField(default=dict, blank=True)
    analysis_data = models.JSONField(default=dict, blank=True)
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        ordering = ["name", "id"]

    def __str__(self) -> str:
        return self.name


class SeizureAttachment(models.Model):
    seizure_record = models.ForeignKey(SeizureRecord, on_delete=models.CASCADE, related_name="attachments")
    file = models.ImageField(upload_to="seizures/attachments/")
    description = models.CharField(max_length=180, blank=True)
    analysis_data = models.JSONField(default=dict, blank=True)
    sort_order = models.PositiveIntegerField(default=0)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ["sort_order", "id"]

    def __str__(self) -> str:
        return self.description or self.file.name
