# KHADAMAT Dynamic Forms stage 1 — initial versioned schema.
import django.core.validators
import django.db.models.deletion
from django.db import migrations, models


class Migration(migrations.Migration):
    initial = True

    dependencies = [
        ("catalog", "0001_initial"),
    ]

    operations = [
        migrations.CreateModel(
            name="FormTemplate",
            fields=[
                ("id", models.BigAutoField(auto_created=True, primary_key=True, serialize=False, verbose_name="ID")),
                ("name", models.CharField(max_length=180)),
                ("is_active", models.BooleanField(default=True)),
                ("created_at", models.DateTimeField(auto_now_add=True)),
                ("updated_at", models.DateTimeField(auto_now=True)),
                ("service", models.OneToOneField(on_delete=django.db.models.deletion.PROTECT, related_name="form_template", to="catalog.service")),
            ],
            options={"ordering": ("service_id",)},
        ),
        migrations.CreateModel(
            name="FormVersion",
            fields=[
                ("id", models.BigAutoField(auto_created=True, primary_key=True, serialize=False, verbose_name="ID")),
                ("number", models.PositiveIntegerField(validators=[django.core.validators.MinValueValidator(1)])),
                ("title", models.CharField(max_length=180)),
                ("status", models.CharField(choices=[("draft", "Draft"), ("published", "Published"), ("archived", "Archived")], default="draft", editable=False, max_length=12)),
                ("published_at", models.DateTimeField(blank=True, editable=False, null=True)),
                ("created_at", models.DateTimeField(auto_now_add=True)),
                ("updated_at", models.DateTimeField(auto_now=True)),
                ("template", models.ForeignKey(on_delete=django.db.models.deletion.PROTECT, related_name="versions", to="service_forms.formtemplate")),
            ],
            options={"ordering": ("-number", "-id")},
        ),
        migrations.CreateModel(
            name="FormSection",
            fields=[
                ("id", models.BigAutoField(auto_created=True, primary_key=True, serialize=False, verbose_name="ID")),
                ("title", models.CharField(max_length=180)),
                ("description", models.TextField(blank=True)),
                ("sort_order", models.PositiveIntegerField(default=0)),
                ("version", models.ForeignKey(on_delete=django.db.models.deletion.PROTECT, related_name="sections", to="service_forms.formversion")),
            ],
            options={"ordering": ("sort_order", "id")},
        ),
        migrations.CreateModel(
            name="FormField",
            fields=[
                ("id", models.BigAutoField(auto_created=True, primary_key=True, serialize=False, verbose_name="ID")),
                ("key", models.CharField(max_length=80, validators=[django.core.validators.RegexValidator(message="Field key must start with a letter and contain only Latin letters, digits and underscores.", regex="^[A-Za-z][A-Za-z0-9_]*$")])),
                ("label", models.CharField(max_length=180)),
                ("field_type", models.CharField(choices=[("text", "Text"), ("textarea", "Textarea"), ("number", "Number"), ("currency", "Currency"), ("select", "Select"), ("multi_select", "Multi-select"), ("radio", "Radio"), ("boolean", "Boolean"), ("date", "Date"), ("datetime", "DateTime"), ("url", "URL"), ("file", "File")], max_length=20)),
                ("required", models.BooleanField(default=False)),
                ("help_text", models.CharField(blank=True, max_length=500)),
                ("placeholder", models.CharField(blank=True, max_length=180)),
                ("options", models.JSONField(blank=True, default=list)),
                ("validation", models.JSONField(blank=True, default=dict)),
                ("sort_order", models.PositiveIntegerField(default=0)),
                ("section", models.ForeignKey(on_delete=django.db.models.deletion.PROTECT, related_name="fields", to="service_forms.formsection")),
            ],
            options={"ordering": ("sort_order", "id")},
        ),
        migrations.AddConstraint(
            model_name="formversion",
            constraint=models.UniqueConstraint(fields=("template", "number"), name="forms_unique_template_version"),
        ),
        migrations.AddConstraint(
            model_name="formversion",
            constraint=models.UniqueConstraint(condition=models.Q(status="published"), fields=("template",), name="forms_one_published_per_template"),
        ),
        migrations.AddConstraint(
            model_name="formfield",
            constraint=models.UniqueConstraint(fields=("section", "key"), name="forms_unique_field_key_section"),
        ),
    ]
