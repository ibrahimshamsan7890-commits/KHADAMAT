
from django.contrib import admin

from .models import Sector, Service


@admin.register(Sector)
class SectorAdmin(admin.ModelAdmin):
    list_display = (
        "id",
        "name",
        "slug",
        "sort_order",
        "is_active",
        "updated_at",
    )

    list_display_links = ("id", "name")
    list_editable = ("sort_order", "is_active")
    list_filter = ("is_active",)
    search_fields = ("name", "slug")
    ordering = ("sort_order", "id")

    readonly_fields = (
        "created_at",
        "updated_at",
    )


@admin.register(Service)
class ServiceAdmin(admin.ModelAdmin):
    list_display = (
        "id",
        "name",
        "sector",
        "sort_order",
        "is_active",
        "updated_at",
    )

    list_display_links = ("id", "name")
    list_editable = ("sort_order", "is_active")
    list_filter = ("sector", "is_active")
    search_fields = (
        "name",
        "slug",
        "sector__name",
    )
    ordering = ("sort_order", "id")
    list_select_related = ("sector",)

    autocomplete_fields = ("sector",)

    readonly_fields = (
        "created_at",
        "updated_at",
    )
