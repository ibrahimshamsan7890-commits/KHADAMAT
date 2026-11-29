
from rest_framework import generics, permissions
from rest_framework.exceptions import ValidationError

from .models import Sector, Service
from .serializers import SectorSerializer, ServiceSerializer


class SectorListView(generics.ListAPIView):
    serializer_class = SectorSerializer
    permission_classes = [permissions.AllowAny]
    pagination_class = None

    def get_queryset(self):
        return Sector.objects.filter(is_active=True)


class ServiceListView(generics.ListAPIView):
    serializer_class = ServiceSerializer
    permission_classes = [permissions.AllowAny]
    pagination_class = None

    def get_queryset(self):
        queryset = Service.objects.filter(
            is_active=True,
            sector__is_active=True,
        ).select_related("sector")

        sector_id = self.request.query_params.get("sector_id")

        if sector_id is not None:
            try:
                parsed_id = int(sector_id)
                if parsed_id <= 0:
                    raise ValueError
            except (ValueError, TypeError):
                raise ValidationError({
                    "sector_id": "Must be a positive integer."
                })

            queryset = queryset.filter(sector_id=parsed_id)

        return queryset


class ServiceDetailView(generics.RetrieveAPIView):
    serializer_class = ServiceSerializer
    permission_classes = [permissions.AllowAny]

    def get_queryset(self):
        return Service.objects.filter(
            is_active=True,
            sector__is_active=True,
        ).select_related("sector")
