from django.db import migrations


class Migration(migrations.Migration):

    dependencies = [
        ("catalog", "0006_remove_dynamicformtemplate_is_base"),
    ]

    operations = [
        migrations.RemoveField(
            model_name="dynamicformtemplate",
            name="is_default",
        ),
        migrations.RemoveField(
            model_name="objectcategory",
            name="is_default",
        ),
    ]

