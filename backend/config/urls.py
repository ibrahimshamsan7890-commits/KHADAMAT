
from django.contrib import admin
from django.urls import include, path

from .health import health_check


urlpatterns = [
    path("admin/", admin.site.urls),

    path(
        "api/accounts/",
        include("accounts.urls"),
    ),

    path(
        "api/catalog/",
        include("catalog.urls"),
    ),

    path(
        "api/health/",
        health_check,
        name="health-check",
    ),
]
