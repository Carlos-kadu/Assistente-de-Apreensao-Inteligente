# Generated manually to match the initial documents app models.
from django.conf import settings
from django.db import migrations, models
import django.db.models.deletion


class Migration(migrations.Migration):

    initial = True

    dependencies = [
        ("custody", "0001_initial"),
        migrations.swappable_dependency(settings.AUTH_USER_MODEL),
    ]

    operations = [
        migrations.CreateModel(
            name="GeneratedDocument",
            fields=[
                ("id", models.BigAutoField(auto_created=True, primary_key=True, serialize=False, verbose_name="ID")),
                ("file", models.FileField(upload_to="documents/")),
                ("template_name", models.CharField(default="pcdf-auto-apreensao", max_length=120)),
                ("generated_at", models.DateTimeField(auto_now_add=True)),
                ("generated_by", models.ForeignKey(blank=True, null=True, on_delete=django.db.models.deletion.SET_NULL, to=settings.AUTH_USER_MODEL)),
                ("seizure_record", models.OneToOneField(on_delete=django.db.models.deletion.CASCADE, related_name="generated_document", to="custody.seizurerecord")),
            ],
            options={
                "ordering": ["-generated_at", "-id"],
            },
        ),
    ]
