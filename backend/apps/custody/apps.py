from django.apps import AppConfig
from importlib import import_module
from django.utils.translation import gettext_lazy as _


class CustodyConfig(AppConfig):
    default_auto_field = "django.db.models.BigAutoField"
    name = "apps.custody"
    verbose_name = _("Custódia")

    def ready(self):
        import_module("apps.custody.signals")
