from django.db.models.signals import pre_delete
from django.dispatch import receiver

from apps.documents.models import GeneratedDocument


@receiver(pre_delete, sender=GeneratedDocument)
def delete_generated_document_file(sender, instance: GeneratedDocument, **kwargs):
    """
    Remove the physical PDF file from storage when the DB row is deleted.

    This also covers cascade deletion when a SeizureRecord is removed.
    """
    if instance.file:
        instance.file.delete(save=False)
