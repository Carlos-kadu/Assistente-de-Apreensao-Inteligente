from django.apps import AppConfig
from django.utils.translation import gettext_lazy as _


class CustodyConfig(AppConfig):
    default_auto_field = "django.db.models.BigAutoField"
    name = "apps.custody"
    verbose_name = _("Custódia")
