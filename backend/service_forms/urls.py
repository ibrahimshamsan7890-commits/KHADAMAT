from django.urls import path

from .views import PublishedServiceFormView

app_name = "service_forms"

urlpatterns = [
    path(
        "services/<int:service_id>/",
        PublishedServiceFormView.as_view(),
        name="published-service-form",
    ),
]
