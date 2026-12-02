# KHADAMAT — customer service-order drafts.
import django.db.models.deletion
from django.conf import settings
from django.db import migrations, models


class Migration(migrations.Migration):
    initial = True

    dependencies = [
        migrations.swappable_dependency(settings.AUTH_USER_MODEL),
        ("catalog", "0001_initial"),
        ("service_forms", "0001_initial"),
    ]

    operations = [
        migrations.CreateModel(
            name="ServiceOrder",
            fields=[
                ("id", models.BigAutoField(auto_created=True, primary_key=True, serialize=False, verbose_name="ID")),
                ("status", models.CharField(choices=[("draft", "Draft"), ("submitted", "Submitted")], default="draft", max_length=12)),
                ("answers", models.JSONField(blank=True, default=dict)),
                ("created_at", models.DateTimeField(auto_now_add=True)),
                ("updated_at", models.DateTimeField(auto_now=True)),
                ("customer", models.ForeignKey(on_delete=django.db.models.deletion.CASCADE, related_name="service_orders", to=settings.AUTH_USER_MODEL)),
                ("form_version", models.ForeignKey(on_delete=django.db.models.deletion.PROTECT, related_name="orders", to="service_forms.formversion")),
                ("service", models.ForeignKey(on_delete=django.db.models.deletion.PROTECT, related_name="orders", to="catalog.service")),
            ],
            options={"ordering": ("-updated_at", "-id")},
        ),
        migrations.AddConstraint(
            model_name="serviceorder",
            constraint=models.UniqueConstraint(
                condition=models.Q(status="draft"),
                fields=("customer", "service"),
                name="orders_one_open_draft_per_customer_service",
            ),
        ),
    ]
