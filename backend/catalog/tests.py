
from django.urls import reverse
from rest_framework import status
from rest_framework.test import APITestCase

from .models import Sector, Service


class CatalogAPITests(APITestCase):

    @classmethod
    def setUpTestData(cls):
        cls.sector = Sector.objects.create(
            name="التسويق والميديا",
            slug="marketing-media",
            sort_order=1,
            is_active=True,
        )

        cls.second_sector = Sector.objects.create(
            name="البرمجة والحلول التقنية",
            slug="software-technology",
            sort_order=2,
            is_active=True,
        )

        cls.inactive_sector = Sector.objects.create(
            name="قطاع غير نشط",
            slug="inactive-sector",
            is_active=False,
        )

        cls.service = Service.objects.create(
            sector=cls.sector,
            name="إدارة وسائل التواصل الاجتماعي",
            slug="social-media-management",
            sort_order=1,
            is_active=True,
        )

        cls.second_service = Service.objects.create(
            sector=cls.second_sector,
            name="تطوير المواقع",
            slug="web-development",
            is_active=True,
        )

        cls.inactive_service = Service.objects.create(
            sector=cls.sector,
            name="خدمة معطلة",
            slug="inactive-service",
            is_active=False,
        )

        cls.hidden_service = Service.objects.create(
            sector=cls.inactive_sector,
            name="خدمة بقطاع معطل",
            slug="hidden-service",
            is_active=True,
        )

    def test_sectors_list_shows_active_only(self):
        response = self.client.get(
            reverse("catalog:sector-list")
        )

        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual(len(response.data), 2)

        ids = {item["id"] for item in response.data}
        self.assertIn(self.sector.id, ids)
        self.assertIn(self.second_sector.id, ids)
        self.assertNotIn(self.inactive_sector.id, ids)

    def test_services_list_shows_active_only(self):
        response = self.client.get(
            reverse("catalog:service-list")
        )

        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual(len(response.data), 2)

        ids = {item["id"] for item in response.data}
        self.assertIn(self.service.id, ids)
        self.assertIn(self.second_service.id, ids)
        self.assertNotIn(self.inactive_service.id, ids)
        self.assertNotIn(self.hidden_service.id, ids)

    def test_filter_services_by_sector(self):
        response = self.client.get(
            reverse("catalog:service-list"),
            {"sector_id": self.sector.id},
        )

        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual(len(response.data), 1)
        self.assertEqual(
            response.data[0]["id"],
            self.service.id,
        )

    def test_invalid_sector_id_returns_400(self):
        url = reverse("catalog:service-list")

        for invalid_value in ["abc", "0", "-1", "1.5"]:
            with self.subTest(value=invalid_value):
                response = self.client.get(
                    url,
                    {"sector_id": invalid_value},
                )
                self.assertEqual(
                    response.status_code,
                    status.HTTP_400_BAD_REQUEST,
                )

    def test_active_service_detail(self):
        response = self.client.get(
            reverse(
                "catalog:service-detail",
                args=[self.service.id],
            )
        )

        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual(
            response.data["name"],
            self.service.name,
        )
        self.assertEqual(
            response.data["sector_name"],
            self.sector.name,
        )

    def test_inactive_service_returns_404(self):
        for service in [
            self.inactive_service,
            self.hidden_service,
        ]:
            with self.subTest(service_id=service.id):
                response = self.client.get(
                    reverse(
                        "catalog:service-detail",
                        args=[service.id],
                    )
                )
                self.assertEqual(
                    response.status_code,
                    status.HTTP_404_NOT_FOUND,
                )

    def test_anonymous_cannot_create_service(self):
        response = self.client.post(
            reverse("catalog:service-list"),
            {
                "name": "خدمة غير مصرح بها",
                "slug": "unauthorized-service",
                "sector": self.sector.id,
            },
            format="json",
        )

        self.assertEqual(
            response.status_code,
            status.HTTP_405_METHOD_NOT_ALLOWED,
        )

        self.assertFalse(
            Service.objects.filter(
                slug="unauthorized-service"
            ).exists()
        )

    def test_service_cannot_be_modified_or_deleted(self):
        url = reverse(
            "catalog:service-detail",
            args=[self.service.id],
        )

        for method in ["put", "patch", "delete"]:
            with self.subTest(method=method):
                response = getattr(self.client, method)(
                    url,
                    {"name": "تم التعديل"},
                    format="json",
                )
                self.assertEqual(
                    response.status_code,
                    status.HTTP_405_METHOD_NOT_ALLOWED,
                )

        self.service.refresh_from_db()
        self.assertEqual(
            self.service.name,
            "إدارة وسائل التواصل الاجتماعي",
        )

    def test_anonymous_cannot_create_sector(self):
        response = self.client.post(
            reverse("catalog:sector-list"),
            {
                "name": "قطاع غير مصرح به",
                "slug": "unauthorized-sector",
            },
            format="json",
        )

        self.assertEqual(
            response.status_code,
            status.HTTP_405_METHOD_NOT_ALLOWED,
        )
