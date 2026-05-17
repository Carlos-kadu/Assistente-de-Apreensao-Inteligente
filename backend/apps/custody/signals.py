from django.db.models.signals import post_delete, pre_save
from django.dispatch import receiver

from apps.custody.models import SeizureItemAttachment


@receiver(post_delete, sender=SeizureItemAttachment)
def delete_attachment_file_on_row_delete(sender, instance: SeizureItemAttachment, **kwargs):
    """
    Remove the physical file when an attachment row is deleted.

    This also covers cascade deletion when SeizureItem is removed.
    """
    if instance.file:
        instance.file.delete(save=False)


@receiver(pre_save, sender=SeizureItemAttachment)
def delete_old_attachment_file_on_replace(sender, instance: SeizureItemAttachment, **kwargs):
    """
    When replacing attachment file for same row, remove the previous file from storage.
    """
    if not instance.pk:
        return

    try:
        old = SeizureItemAttachment.objects.get(pk=instance.pk)
    except SeizureItemAttachment.DoesNotExist:
        return

    old_file = getattr(old, "file", None)
    new_file = getattr(instance, "file", None)
    if old_file and new_file and old_file.name != new_file.name:
        old_file.delete(save=False)
