from django.core.exceptions import ValidationError
from django.urls import reverse
from rest_framework import status
from rest_framework.test import APITestCase

from catalog.models import Sector, Service
from .models import FormField, FormSection, FormTemplate, FormVersion


class PublishedFormTests(APITestCase):
    @classmethod
    def setUpTestData(cls):
        cls.sector = Sector.objects.create(name="التسويق والميديا", slug="marketing", is_active=True)
        cls.service = Service.objects.create(sector=cls.sector, name="حملة", slug="campaign", is_active=True)
        cls.template = FormTemplate.objects.create(service=cls.service, name="بيانات الحملة")

    def setUp(self):
        self.url = reverse("service_forms:published-service-form", args=[self.service.pk])

    def make_draft(self, number=1, field_type=FormField.FieldType.TEXT, options=None):
        version = FormVersion.objects.create(
            template=self.template, number=number, title=f"نموذج {number}"
        )
        section = FormSection.objects.create(version=version, title="التفاصيل", sort_order=1)
        field = FormField.objects.create(
            section=section, key="campaign_name", label="اسم الحملة",
            field_type=field_type, required=True, options=options or [], sort_order=1,
        )
        return version, section, field

    def test_draft_schema_is_not_visible(self):
        self.make_draft()
        self.assertEqual(self.client.get(self.url).status_code, status.HTTP_404_NOT_FOUND)

    def test_published_form_contains_version_sections_and_fields(self):
        version, section, field = self.make_draft()
        version.publish()
        response = self.client.get(self.url)
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual(response.data["service_id"], self.service.pk)
        self.assertEqual(response.data["version"], 1)
        self.assertEqual(response.data["title"], "نموذج 1")
        self.assertEqual(response.data["sections"][0]["id"], section.pk)
        self.assertEqual(response.data["sections"][0]["fields"][0]["key"], field.key)
        self.assertEqual(response.data["sections"][0]["fields"][0]["type"], "text")
        self.assertTrue(response.data["sections"][0]["fields"][0]["required"])

    def test_invalid_service_and_unpublished_form_return_404(self):
        self.assertEqual(self.client.get(reverse("service_forms:published-service-form", args=[999999])).status_code, 404)
        self.assertEqual(self.client.get(self.url).status_code, 404)

    def test_inactive_service_sector_and_template_are_hidden(self):
        version, _, _ = self.make_draft()
        version.publish()
        self.template.is_active = False
        self.template.save(update_fields=["is_active"])
        self.assertEqual(self.client.get(self.url).status_code, 404)
        self.template.is_active = True
        self.template.save(update_fields=["is_active"])
        self.service.is_active = False
        self.service.save(update_fields=["is_active"])
        self.assertEqual(self.client.get(self.url).status_code, 404)
        self.service.is_active = True
        self.service.save(update_fields=["is_active"])
        self.sector.is_active = False
        self.sector.save(update_fields=["is_active"])
        self.assertEqual(self.client.get(self.url).status_code, 404)

    def test_only_one_published_version_and_old_schema_is_preserved(self):
        first, _, first_field = self.make_draft(number=1)
        first.publish()
        second, _, _ = self.make_draft(number=2)
        second.publish()
        first.refresh_from_db()
        self.assertEqual(first.status, FormVersion.Status.ARCHIVED)
        self.assertEqual(FormVersion.objects.filter(template=self.template, status=FormVersion.Status.PUBLISHED).count(), 1)
        self.assertEqual(FormField.objects.get(pk=first_field.pk).label, "اسم الحملة")
        self.assertEqual(self.client.get(self.url).data["version"], 2)

    def test_publishing_requires_section_with_field(self):
        draft = FormVersion.objects.create(template=self.template, number=1, title="فارغ")
        with self.assertRaises(ValidationError):
            draft.publish()
        draft.refresh_from_db()
        self.assertEqual(draft.status, FormVersion.Status.DRAFT)

    def test_published_fields_and_sections_cannot_be_mutated_by_model_save(self):
        version, section, field = self.make_draft()
        version.publish()
        field.label = "حقل مختلف"
        with self.assertRaises(ValidationError):
            field.save()
        section.title = "قسم مختلف"
        with self.assertRaises(ValidationError):
            section.save()
        version.title = "تعديل بعد النشر"
        with self.assertRaises(ValidationError):
            version.save()

    def test_cannot_move_published_fields_or_sections_to_a_new_draft(self):
        version, section, field = self.make_draft()
        version.publish()
        next_version = FormVersion.objects.create(template=self.template, number=2, title="جديد")
        next_section = FormSection.objects.create(version=next_version, title="جديد")
        field.section = next_section
        with self.assertRaises(ValidationError):
            field.save()
        section.version = next_version
        with self.assertRaises(ValidationError):
            section.save()

    def test_choice_field_options_validation(self):
        version = FormVersion.objects.create(template=self.template, number=1, title="خيارات")
        section = FormSection.objects.create(version=version, title="اختيارات")
        with self.assertRaises(ValidationError):
            FormField.objects.create(section=section, key="choice", label="اختيار", field_type="select", options=[])
        field = FormField.objects.create(
            section=section, key="choice", label="اختيار", field_type="select",
            options=[{"value": "a", "label": "الأول"}, {"value": "b", "label": "الثاني"}],
        )
        self.assertEqual(field.options[1]["value"], "b")

    def test_public_form_endpoint_is_read_only(self):
        version, _, _ = self.make_draft()
        version.publish()
        for method in ("post", "put", "patch", "delete"):
            with self.subTest(method=method):
                response = getattr(self.client, method)(self.url, {}, format="json")
                self.assertEqual(response.status_code, status.HTTP_405_METHOD_NOT_ALLOWED)
