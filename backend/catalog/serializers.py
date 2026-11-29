
from rest_framework import serializers

from .models import Sector, Service


class SectorSerializer(serializers.ModelSerializer):
    class Meta:
        model = Sector
        fields = [
            "id",
            "name",
            "slug",
            "description",
            "sort_order",
        ]
        read_only_fields = fields


class ServiceSerializer(serializers.ModelSerializer):
    sector_name = serializers.CharField(
        source="sector.name",
        read_only=True,
    )

    class Meta:
        model = Service
        fields = [
            "id",
            "sector",
            "sector_name",
            "name",
            "slug",
            "short_description",
            "description",
            "sort_order",
        ]
        read_only_fields = fields
