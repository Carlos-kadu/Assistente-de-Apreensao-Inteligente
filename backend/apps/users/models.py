from django.contrib.auth.models import AbstractUser
from django.db import models
from django.utils.translation import gettext_lazy as _


class UserRole(models.TextChoices):
    DELEGADO = "delegado", _("Delegado")
    AGENTE = "agente", _("Agente")
    ESCRIVAO = "escrivao", _("Escrivão")


class User(AbstractUser):
    registration_number = models.CharField(
        max_length=20,
        blank=True,
        null=True,
        verbose_name=_("Matrícula"),
        help_text=_("Número de matrícula funcional"),
    )
    role = models.CharField(
        max_length=20,
        choices=UserRole.choices,
        default=UserRole.AGENTE,
        verbose_name=_("Função"),
        help_text=_("Função do usuário no sistema"),
    )
    is_admin = models.BooleanField(
        default=False,
        verbose_name=_("Administrador"),
        help_text=_("Indica se o usuário tem privilégios administrativos no sistema"),
    )

    class Meta:
        verbose_name = _("Usuário")
        verbose_name_plural = _("Usuários")
        ordering = ["username"]

    def save(self, *args, **kwargs):
        if self.role == UserRole.DELEGADO:
            self.is_admin = True
        super().save(*args, **kwargs)

    def __str__(self):
        return f"{self.get_full_name() or self.username} ({self.get_role_display()})"
