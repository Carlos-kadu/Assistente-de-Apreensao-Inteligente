from django.conf import settings
from django.db import models

from apps.custody.models import SeizureRecord


class GeneratedDocument(models.Model):
    seizure_record = models.OneToOneField(SeizureRecord, on_delete=models.CASCADE, related_name="generated_document")
    file = models.FileField(upload_to="documents/")
    template_name = models.CharField(max_length=120, default="pcdf-auto-apreensao")
    generated_by = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.SET_NULL, null=True, blank=True)
    generated_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ["-generated_at", "-id"]

    def __str__(self) -> str:
        return f"PDF {self.seizure_record_id}"
