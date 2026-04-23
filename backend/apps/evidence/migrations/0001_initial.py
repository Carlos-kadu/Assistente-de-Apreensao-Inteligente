from django.db import migrations, models


class Migration(migrations.Migration):
    initial = True

    dependencies = []

    operations = [
        migrations.CreateModel(
            name="EvidenceRecord",
            fields=[
                ("id", models.BigAutoField(auto_created=True, primary_key=True, serialize=False, verbose_name="ID")),
                (
                    "category",
                    models.CharField(
                        choices=[
                            ("FIREARM", "Arma de Fogo"),
                            ("PHONE", "Celular"),
                            ("NARCOTIC", "Entorpecente"),
                            ("VEHICLE", "Veiculo"),
                            ("DOCUMENT", "Documento"),
                            ("OTHER", "Outro"),
                        ],
                        max_length=20,
                    ),
                ),
                ("brand", models.CharField(blank=True, max_length=120)),
                ("model_name", models.CharField(blank=True, max_length=120)),
                ("serial_number", models.CharField(blank=True, max_length=120)),
                ("imei", models.CharField(blank=True, max_length=30)),
                ("license_plate", models.CharField(blank=True, max_length=20)),
                (
                    "condition",
                    models.CharField(
                        choices=[
                            ("NEW", "Novo"),
                            ("USED", "Usado"),
                            ("DAMAGED", "Danificado/Avariado"),
                        ],
                        default="USED",
                        max_length=20,
                    ),
                ),
                ("responsible_team", models.CharField(max_length=120)),
                ("narrative", models.TextField(blank=True)),
                ("llm_raw_response", models.TextField(blank=True)),
                ("captured_at", models.DateTimeField(auto_now_add=True)),
            ],
        )
    ]
