# Generated manually to match the initial custody app models.
from django.conf import settings
from django.db import migrations, models
import django.db.models.deletion
import django.utils.timezone


class Migration(migrations.Migration):

    initial = True

    dependencies = [
        ("catalog", "0001_initial"),
        ("operations", "0001_initial"),
        migrations.swappable_dependency(settings.AUTH_USER_MODEL),
    ]

    operations = [
        migrations.CreateModel(
            name="Suspect",
            fields=[
                ("id", models.BigAutoField(auto_created=True, primary_key=True, serialize=False, verbose_name="ID")),
                ("full_name", models.CharField(max_length=180)),
                ("nickname", models.CharField(blank=True, max_length=120)),
                ("document_number", models.CharField(blank=True, max_length=40)),
                ("apprehension_address", models.CharField(max_length=255)),
                ("notes", models.TextField(blank=True)),
                ("created_at", models.DateTimeField(auto_now_add=True)),
                ("operation", models.ForeignKey(on_delete=django.db.models.deletion.CASCADE, related_name="suspects", to="operations.operation")),
            ],
            options={
                "ordering": ["full_name", "id"],
            },
        ),
        migrations.CreateModel(
            name="SeizureRecord",
            fields=[
                ("id", models.BigAutoField(auto_created=True, primary_key=True, serialize=False, verbose_name="ID")),
                ("title", models.CharField(max_length=180)),
                ("location_address", models.CharField(blank=True, max_length=255)),
                ("event_date", models.DateField(default=django.utils.timezone.localdate)),
                ("status", models.CharField(choices=[("DRAFT", "Rascunho"), ("REVIEW", "Em revisao"), ("CLOSED", "Encerrado")], default="DRAFT", max_length=20)),
                ("narrative", models.TextField(blank=True)),
                ("dynamic_fields", models.JSONField(blank=True, default=dict)),
                ("closed_at", models.DateTimeField(blank=True, null=True)),
                ("locked_at", models.DateTimeField(blank=True, null=True)),
                ("created_at", models.DateTimeField(auto_now_add=True)),
                ("updated_at", models.DateTimeField(auto_now=True)),
                ("category", models.ForeignKey(on_delete=django.db.models.deletion.PROTECT, related_name="seizure_records", to="catalog.objectcategory")),
                ("duplicate_of", models.ForeignKey(blank=True, null=True, on_delete=django.db.models.deletion.SET_NULL, related_name="duplicates", to="custody.seizurerecord")),
                ("operation", models.ForeignKey(on_delete=django.db.models.deletion.CASCADE, related_name="seizure_records", to="operations.operation")),
                ("created_by", models.ForeignKey(blank=True, null=True, on_delete=django.db.models.deletion.SET_NULL, related_name="created_seizure_records", to=settings.AUTH_USER_MODEL)),
                ("updated_by", models.ForeignKey(blank=True, null=True, on_delete=django.db.models.deletion.SET_NULL, related_name="updated_seizure_records", to=settings.AUTH_USER_MODEL)),
                ("suspect", models.ForeignKey(blank=True, null=True, on_delete=django.db.models.deletion.SET_NULL, related_name="seizure_records", to="custody.suspect")),
            ],
            options={
                "ordering": ["-event_date", "-id"],
            },
        ),
        migrations.CreateModel(
            name="SeizedItem",
            fields=[
                ("id", models.BigAutoField(auto_created=True, primary_key=True, serialize=False, verbose_name="ID")),
                ("name", models.CharField(max_length=180)),
                ("quantity", models.PositiveIntegerField(default=1)),
                ("dynamic_data", models.JSONField(blank=True, default=dict)),
                ("analysis_data", models.JSONField(blank=True, default=dict)),
                ("created_at", models.DateTimeField(auto_now_add=True)),
                ("updated_at", models.DateTimeField(auto_now=True)),
                ("category", models.ForeignKey(on_delete=django.db.models.deletion.PROTECT, related_name="seized_items", to="catalog.objectcategory")),
                ("seizure_record", models.ForeignKey(on_delete=django.db.models.deletion.CASCADE, related_name="items", to="custody.seizurerecord")),
            ],
            options={
                "ordering": ["name", "id"],
            },
        ),
        migrations.CreateModel(
            name="SeizureAttachment",
            fields=[
                ("id", models.BigAutoField(auto_created=True, primary_key=True, serialize=False, verbose_name="ID")),
                ("file", models.ImageField(upload_to="seizures/attachments/")),
                ("description", models.CharField(blank=True, max_length=180)),
                ("analysis_data", models.JSONField(blank=True, default=dict)),
                ("sort_order", models.PositiveIntegerField(default=0)),
                ("created_at", models.DateTimeField(auto_now_add=True)),
                ("seizure_record", models.ForeignKey(on_delete=django.db.models.deletion.CASCADE, related_name="attachments", to="custody.seizurerecord")),
            ],
            options={
                "ordering": ["sort_order", "id"],
            },
        ),
    ]
