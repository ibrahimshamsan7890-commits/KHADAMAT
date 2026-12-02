from django.conf import settings
from django.db import models
from django.db.models import Q


class ServiceOrder(models.Model):
    """One requested service, bound to the exact form version it started with."""

    class Status(models.TextChoices):
        DRAFT = "draft", "Draft"
        SUBMITTED = "submitted", "Submitted"

    customer = models.ForeignKey(
        settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name="service_orders"
    )
    service = models.ForeignKey(
        "catalog.Service", on_delete=models.PROTECT, related_name="orders"
    )
    form_version = models.ForeignKey(
        "service_forms.FormVersion", on_delete=models.PROTECT, related_name="orders"
    )
    status = models.CharField(max_length=12, choices=Status.choices, default=Status.DRAFT)
    answers = models.JSONField(default=dict, blank=True)
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        ordering = ("-updated_at", "-id")
        constraints = [
            models.UniqueConstraint(
                fields=("customer", "service"),
                condition=Q(status="draft"),
                name="orders_one_open_draft_per_customer_service",
            ),
        ]

    def __str__(self):
        return f"Order #{self.pk} / {self.customer_id} / {self.service_id}"
