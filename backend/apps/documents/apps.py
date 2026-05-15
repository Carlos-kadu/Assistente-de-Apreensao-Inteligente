from django.apps import AppConfig
from importlib import import_module


class DocumentsConfig(AppConfig):
    default_auto_field = "django.db.models.BigAutoField"
    name = "apps.documents"

    def ready(self):
        # Register model signals (e.g. physical file cleanup on delete).
        import_module("apps.documents.signals")
