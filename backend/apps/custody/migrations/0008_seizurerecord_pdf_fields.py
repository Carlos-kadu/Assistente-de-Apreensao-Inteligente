from django.conf import settings
from django.db import migrations, models
import django.db.models.deletion


class Migration(migrations.Migration):

    dependencies = [
        ("custody", "0007_seizureitem_identifier_seizureitemattachment"),
        migrations.swappable_dependency(settings.AUTH_USER_MODEL),
    ]

    operations = [
        migrations.AddField(
            model_name="seizurerecord",
            name="absent_resident_witness_json",
            field=models.JSONField(blank=True, default=dict, verbose_name="Testemunha Morador Ausente"),
        ),
        migrations.AddField(
            model_name="seizurerecord",
            name="authority_name_text",
            field=models.CharField(blank=True, max_length=180, null=True, verbose_name="Nome da Autoridade"),
        ),
        migrations.AddField(
            model_name="seizurerecord",
            name="authority_registration_text",
            field=models.CharField(blank=True, max_length=50, null=True, verbose_name="Matricula da Autoridade"),
        ),
        migrations.AddField(
            model_name="seizurerecord",
            name="authority_user",
            field=models.ForeignKey(
                blank=True,
                null=True,
                on_delete=django.db.models.deletion.SET_NULL,
                related_name="authority_seizure_records",
                to=settings.AUTH_USER_MODEL,
                verbose_name="Autoridade Policial",
            ),
        ),
        migrations.AddField(
            model_name="seizurerecord",
            name="complementary_notes",
            field=models.TextField(blank=True, null=True, verbose_name="Observacoes Complementares"),
        ),
        migrations.AddField(
            model_name="seizurerecord",
            name="diligence_address_text",
            field=models.TextField(blank=True, null=True, verbose_name="Endereco da Diligencia"),
        ),
        migrations.AddField(
            model_name="seizurerecord",
            name="diligence_city",
            field=models.CharField(blank=True, max_length=100, null=True, verbose_name="Cidade da Diligencia"),
        ),
        migrations.AddField(
            model_name="seizurerecord",
            name="diligence_date",
            field=models.DateField(blank=True, null=True, verbose_name="Data da Diligencia"),
        ),
        migrations.AddField(
            model_name="seizurerecord",
            name="document_number",
            field=models.CharField(blank=True, max_length=120, null=True, verbose_name="Numero do Documento"),
        ),
        migrations.AddField(
            model_name="seizurerecord",
            name="force_against_property_notes",
            field=models.TextField(blank=True, null=True, verbose_name="Observacoes Forca Contra Coisas"),
        ),
        migrations.AddField(
            model_name="seizurerecord",
            name="force_against_property_required",
            field=models.BooleanField(blank=True, null=True, verbose_name="Necessidade de Forca Contra Coisas"),
        ),
        migrations.AddField(
            model_name="seizurerecord",
            name="forced_entry_notes",
            field=models.TextField(blank=True, null=True, verbose_name="Observacoes Arrombamento"),
        ),
        migrations.AddField(
            model_name="seizurerecord",
            name="forced_entry_required",
            field=models.BooleanField(blank=True, null=True, verbose_name="Necessidade de Arrombamento"),
        ),
        migrations.AddField(
            model_name="seizurerecord",
            name="issuing_court",
            field=models.CharField(blank=True, max_length=180, null=True, verbose_name="Vara Emissora"),
        ),
        migrations.AddField(
            model_name="seizurerecord",
            name="judge_name",
            field=models.CharField(blank=True, max_length=180, null=True, verbose_name="Nome do Juiz"),
        ),
        migrations.AddField(
            model_name="seizurerecord",
            name="linked_person_text",
            field=models.TextField(blank=True, null=True, verbose_name="Pessoa/Empresa Vinculada"),
        ),
        migrations.AddField(
            model_name="seizurerecord",
            name="process_number",
            field=models.CharField(blank=True, max_length=120, null=True, verbose_name="Numero do Processo"),
        ),
        migrations.AddField(
            model_name="seizurerecord",
            name="protocol_number",
            field=models.CharField(blank=True, max_length=120, null=True, verbose_name="Numero do Protocolo"),
        ),
        migrations.AddField(
            model_name="seizurerecord",
            name="resident_absent",
            field=models.BooleanField(blank=True, null=True, verbose_name="Morador Ausente"),
        ),
        migrations.AddField(
            model_name="seizurerecord",
            name="resident_absent_notes",
            field=models.TextField(blank=True, null=True, verbose_name="Observacoes Morador Ausente"),
        ),
        migrations.AddField(
            model_name="seizurerecord",
            name="resident_cpf",
            field=models.CharField(blank=True, max_length=20, null=True, verbose_name="CPF do Morador"),
        ),
        migrations.AddField(
            model_name="seizurerecord",
            name="resident_name",
            field=models.CharField(blank=True, max_length=180, null=True, verbose_name="Nome do Morador"),
        ),
        migrations.AddField(
            model_name="seizurerecord",
            name="resident_parent_1",
            field=models.CharField(blank=True, max_length=180, null=True, verbose_name="Filiacao 1 do Morador"),
        ),
        migrations.AddField(
            model_name="seizurerecord",
            name="resident_parent_2",
            field=models.CharField(blank=True, max_length=180, null=True, verbose_name="Filiacao 2 do Morador"),
        ),
        migrations.AddField(
            model_name="seizurerecord",
            name="resident_phone",
            field=models.CharField(blank=True, max_length=30, null=True, verbose_name="Telefone do Morador"),
        ),
        migrations.AddField(
            model_name="seizurerecord",
            name="resident_present",
            field=models.BooleanField(blank=True, null=True, verbose_name="Morador Presente"),
        ),
        migrations.AddField(
            model_name="seizurerecord",
            name="resident_rg",
            field=models.CharField(blank=True, max_length=20, null=True, verbose_name="RG do Morador"),
        ),
        migrations.AddField(
            model_name="seizurerecord",
            name="team_name_text",
            field=models.CharField(blank=True, max_length=120, null=True, verbose_name="Equipe Impressa"),
        ),
        migrations.AddField(
            model_name="seizurerecord",
            name="warrant_number",
            field=models.CharField(blank=True, max_length=120, null=True, verbose_name="Numero do Mandado"),
        ),
        migrations.AddField(
            model_name="seizurerecord",
            name="witnesses_json",
            field=models.JSONField(blank=True, default=list, verbose_name="Testemunhas"),
        ),
    ]
