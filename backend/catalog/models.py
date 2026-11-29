
from django.db import models


class Sector(models.Model):
    """قطاع رئيسي يضم مجموعة من الخدمات."""

    name = models.CharField(max_length=150, unique=True)
    slug = models.SlugField(
        max_length=160,
        unique=True,
        allow_unicode=True,
    )
    description = models.TextField(blank=True)
    sort_order = models.PositiveIntegerField(default=0)
    is_active = models.BooleanField(default=True)

    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        ordering = ["sort_order", "id"]
        verbose_name = "Sector"
        verbose_name_plural = "Sectors"

    def __str__(self):
        return self.name


class Service(models.Model):
    """خدمة تابعة لقطاع معين."""

    sector = models.ForeignKey(
        Sector,
        on_delete=models.PROTECT,
        related_name="services",
    )

    name = models.CharField(max_length=180)
    slug = models.SlugField(
        max_length=190,
        allow_unicode=True,
    )

    short_description = models.CharField(
        max_length=300,
        blank=True,
    )
    description = models.TextField(blank=True)

    sort_order = models.PositiveIntegerField(default=0)
    is_active = models.BooleanField(default=True)

    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        ordering = ["sort_order", "id"]
        constraints = [
            models.UniqueConstraint(
                fields=["sector", "slug"],
                name="unique_service_slug_per_sector",
            ),
        ]

    def __str__(self):
        return self.name
