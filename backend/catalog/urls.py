
from django.urls import path

from .views import (
    SectorListView,
    ServiceListView,
    ServiceDetailView,
)

app_name = "catalog"

urlpatterns = [
    path(
        "sectors/",
        SectorListView.as_view(),
        name="sector-list",
    ),
    path(
        "services/",
        ServiceListView.as_view(),
        name="service-list",
    ),
    path(
        "services/<int:pk>/",
        ServiceDetailView.as_view(),
        name="service-detail",
    ),
]
