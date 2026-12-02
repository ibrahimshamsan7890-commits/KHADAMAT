from rest_framework import generics, permissions

from .models import FormVersion
from .serializers import PublishedFormSerializer


class PublishedServiceFormView(generics.RetrieveAPIView):
    """Public read-only schema for an active service's currently published form.

    Deliberately returns 404 for unpublished, inactive, or missing forms.
    """

    serializer_class = PublishedFormSerializer
    permission_classes = (permissions.AllowAny,)
    lookup_url_kwarg = "service_id"
    lookup_field = "template__service_id"

    def get_queryset(self):
        return (
            FormVersion.objects.filter(
                status=FormVersion.Status.PUBLISHED,
                template__is_active=True,
                template__service__is_active=True,
                template__service__sector__is_active=True,
            )
            .select_related("template")
            .prefetch_related("sections__fields")
        )
