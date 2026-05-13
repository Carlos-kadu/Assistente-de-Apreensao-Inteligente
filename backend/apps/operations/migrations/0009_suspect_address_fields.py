from django.db import migrations, models


class Migration(migrations.Migration):
    dependencies = [
        ("operations", "0008_operationapprovalpermission"),
    ]

    operations = [
        migrations.AddField(
            model_name="suspect",
            name="cep",
            field=models.CharField(blank=True, max_length=9, null=True, verbose_name="CEP"),
        ),
        migrations.AddField(
            model_name="suspect",
            name="state",
            field=models.CharField(blank=True, max_length=2, null=True, verbose_name="UF"),
        ),
        migrations.AddField(
            model_name="suspect",
            name="city",
            field=models.CharField(blank=True, max_length=100, null=True, verbose_name="Cidade"),
        ),
        migrations.AddField(
            model_name="suspect",
            name="neighborhood",
            field=models.CharField(blank=True, max_length=100, null=True, verbose_name="Bairro"),
        ),
        migrations.AddField(
            model_name="suspect",
            name="street",
            field=models.CharField(blank=True, max_length=200, null=True, verbose_name="Logradouro"),
        ),
        migrations.AddField(
            model_name="suspect",
            name="number",
            field=models.CharField(blank=True, max_length=20, null=True, verbose_name="Número"),
        ),
        migrations.AddField(
            model_name="suspect",
            name="complement",
            field=models.CharField(blank=True, max_length=200, null=True, verbose_name="Complemento"),
        ),
    ]
