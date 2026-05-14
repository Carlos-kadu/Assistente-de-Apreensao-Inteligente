from django.db import migrations, models


class Migration(migrations.Migration):

    dependencies = [
        ("custody", "0008_seizurerecord_pdf_fields"),
    ]

    operations = [
        migrations.AddField(
            model_name="seizurerecord",
            name="officers_json",
            field=models.JSONField(blank=True, default=list, verbose_name="Policiais Participantes"),
        ),
    ]

