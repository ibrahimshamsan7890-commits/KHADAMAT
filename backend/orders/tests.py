from django.contrib.auth import get_user_model
from django.utils import timezone
from rest_framework import status
from rest_framework.test import APITestCase

from catalog.models import Sector, Service
from service_forms.models import FormTemplate, FormVersion, FormSection, FormField
from .models import ServiceOrder


class DraftOrdersTests(APITestCase):
    def setUp(self):
        self.user = get_user_model().objects.create_user(
            email="one@example.com", password="StrongPassword!123"
        )
        self.user.email_verified_at = timezone.now()
        self.user.save(update_fields=["email_verified_at"])
        self.other = get_user_model().objects.create_user(
            email="two@example.com", password="StrongPassword!123"
        )
        self.other.email_verified_at = timezone.now()
        self.other.save(update_fields=["email_verified_at"])
        self.sector = Sector.objects.create(name="التسويق", slug="marketing")
        self.service = Service.objects.create(
            sector=self.sector, name="إدارة وسائل التواصل", slug="social"
        )
        self.template = FormTemplate.objects.create(service=self.service, name="متطلبات")
        self.version = FormVersion.objects.create(template=self.template, number=1, title="متطلبات")
        section = FormSection.objects.create(version=self.version, title="بيانات")
        FormField.objects.create(
            section=section, key="business_name", label="اسم النشاط", field_type="text", required=True
        )
        FormField.objects.create(
            section=section, key="platforms", label="المنصات", field_type="multi_select",
            options=[{"value": "instagram", "label": "Instagram"}, {"value": "tiktok", "label": "TikTok"}],
        )
        self.version.publish()
        self.url = "/api/orders/drafts/"

    def test_anonymous_cannot_read_or_create_drafts(self):
        self.assertEqual(self.client.get(self.url).status_code, status.HTTP_401_UNAUTHORIZED)
        self.assertEqual(self.client.post(self.url, {"service_id": self.service.pk}, format="json").status_code, 401)

    def test_create_and_reopen_single_draft_for_service(self):
        self.client.force_authenticate(self.user)
        response = self.client.post(self.url, {"service_id": self.service.pk}, format="json")
        self.assertEqual(response.status_code, 201)
        self.assertEqual(response.data["form_version_id"], self.version.pk)
        second = self.client.post(self.url, {"service_id": self.service.pk}, format="json")
        self.assertEqual(second.status_code, 200)
        self.assertEqual(second.data["id"], response.data["id"])
        self.assertEqual(ServiceOrder.objects.count(), 1)

    def test_arabic_english_save_and_reload(self):
        self.client.force_authenticate(self.user)
        draft_id = self.client.post(self.url, {"service_id": self.service.pk}, format="json").data["id"]
        answers = {"business_name": "متجر النور Light Store", "platforms": ["instagram", "tiktok"]}
        response = self.client.patch(f"{self.url}{draft_id}/", {"answers": answers}, format="json")
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.data["answers"], answers)
        self.assertEqual(self.client.get(f"{self.url}{draft_id}/").data["answers"], answers)
        self.assertEqual(self.client.get(self.url, {"service_id": self.service.pk}).data[0]["id"], draft_id)

    def test_other_user_cannot_read_or_edit_draft(self):
        self.client.force_authenticate(self.user)
        draft_id = self.client.post(self.url, {"service_id": self.service.pk}, format="json").data["id"]
        self.client.force_authenticate(self.other)
        self.assertEqual(self.client.get(f"{self.url}{draft_id}/").status_code, 404)
        self.assertEqual(self.client.patch(f"{self.url}{draft_id}/", {"answers": {}}, format="json").status_code, 404)
        self.assertEqual(len(self.client.get(self.url).data), 0)

    def test_reject_unknown_and_invalid_choice(self):
        self.client.force_authenticate(self.user)
        draft_id = self.client.post(self.url, {"service_id": self.service.pk}, format="json").data["id"]
        detail = f"{self.url}{draft_id}/"
        self.assertEqual(self.client.patch(detail, {"answers": {"secret": "x"}}, format="json").status_code, 400)
        self.assertEqual(self.client.patch(detail, {"answers": {"platforms": ["invalid"]}}, format="json").status_code, 400)
        self.assertEqual(self.client.patch(detail, {"answers": {"business_name": ["x"]}}, format="json").status_code, 400)
        self.assertEqual(ServiceOrder.objects.get(pk=draft_id).answers, {})

    def test_draft_keeps_frozen_version_after_new_form_publish(self):
        self.client.force_authenticate(self.user)
        original = self.client.post(self.url, {"service_id": self.service.pk}, format="json").data
        next_version = FormVersion.objects.create(template=self.template, number=2, title="جديد")
        section = FormSection.objects.create(version=next_version, title="جديد")
        FormField.objects.create(section=section, key="new_field", label="جديد", field_type="text")
        next_version.publish()
        reopened = self.client.post(self.url, {"service_id": self.service.pk}, format="json").data
        self.assertEqual(original["form_version_id"], reopened["form_version_id"])
        self.assertEqual(ServiceOrder.objects.count(), 1)

    def test_service_with_no_published_form_is_not_started(self):
        self.client.force_authenticate(self.user)
        empty = Service.objects.create(sector=self.sector, name="أخرى", slug="other")
        response = self.client.post(self.url, {"service_id": empty.pk}, format="json")
        self.assertEqual(response.status_code, 404)
        self.assertEqual(ServiceOrder.objects.count(), 0)

    def test_draft_patch_does_not_accept_status_or_other_columns(self):
        self.client.force_authenticate(self.user)
        draft_id = self.client.post(self.url, {"service_id": self.service.pk}, format="json").data["id"]
        response = self.client.patch(
            f"{self.url}{draft_id}/", {"status": "submitted", "answers": {}}, format="json"
        )
        self.assertEqual(response.status_code, 400)
        self.assertEqual(ServiceOrder.objects.get(pk=draft_id).status, "draft")

    def test_submit_requires_complete_fields_and_keeps_draft_on_failure(self):
        self.client.force_authenticate(self.user)
        draft_id = self.client.post(self.url, {"service_id": self.service.pk}, format="json").data["id"]
        endpoint = f"{self.url}{draft_id}/submit/"
        response = self.client.post(endpoint, {}, format="json")
        self.assertEqual(response.status_code, 400)
        self.assertIn("business_name", response.data["missing_fields"])
        self.assertEqual(ServiceOrder.objects.get(pk=draft_id).status, "draft")
        self.client.patch(
            f"{self.url}{draft_id}/",
            {"answers": {"business_name": "  ", "platforms": ["instagram"]}},
            format="json",
        )
        response = self.client.post(endpoint, {}, format="json")
        self.assertEqual(response.status_code, 400)
        self.assertIn("business_name", response.data["missing_fields"])

    def test_submit_arabic_english_with_platforms_and_read_own_history(self):
        self.client.force_authenticate(self.user)
        draft_id = self.client.post(self.url, {"service_id": self.service.pk}, format="json").data["id"]
        answers = {"business_name": "متجر النور Light Store", "platforms": ["instagram", "tiktok"]}
        self.assertEqual(
            self.client.patch(f"{self.url}{draft_id}/", {"answers": answers}, format="json").status_code,
            200,
        )
        submitted = self.client.post(f"{self.url}{draft_id}/submit/", {}, format="json")
        self.assertEqual(submitted.status_code, 200)
        self.assertEqual(submitted.data["status"], "submitted")
        self.assertEqual(submitted.data["answers"], answers)
        self.assertEqual(ServiceOrder.objects.get(pk=draft_id).form_version_id, self.version.pk)
        self.assertEqual(self.client.get(self.url).data, [])
        history = self.client.get("/api/orders/submitted/")
        self.assertEqual(history.status_code, 200)
        self.assertEqual(len(history.data), 1)
        self.assertEqual(history.data[0]["id"], draft_id)

    def test_submission_retry_is_idempotent_and_cannot_edit_submitted_order(self):
        self.client.force_authenticate(self.user)
        draft_id = self.client.post(self.url, {"service_id": self.service.pk}, format="json").data["id"]
        self.client.patch(
            f"{self.url}{draft_id}/", {"answers": {"business_name": "نشاط"}}, format="json",
        )
        endpoint = f"{self.url}{draft_id}/submit/"
        first = self.client.post(endpoint, {}, format="json")
        self.assertEqual(first.status_code, 200)
        second = self.client.post(endpoint, {}, format="json")
        self.assertEqual(second.status_code, 200)
        self.assertEqual(first.data["id"], second.data["id"])
        self.assertEqual(ServiceOrder.objects.count(), 1)
        self.assertEqual(
            self.client.patch(f"{self.url}{draft_id}/", {"answers": {}}, format="json").status_code,
            404,
        )

    def test_cannot_submit_another_users_draft_or_read_their_orders(self):
        self.client.force_authenticate(self.user)
        draft_id = self.client.post(self.url, {"service_id": self.service.pk}, format="json").data["id"]
        self.client.patch(
            f"{self.url}{draft_id}/", {"answers": {"business_name": "خاص"}}, format="json",
        )
        self.client.force_authenticate(self.other)
        self.assertEqual(
            self.client.post(f"{self.url}{draft_id}/submit/", {}, format="json").status_code,
            404,
        )
        self.assertEqual(self.client.get("/api/orders/submitted/").data, [])
        self.client.force_authenticate(self.user)
        self.client.post(f"{self.url}{draft_id}/submit/", {}, format="json")
        self.client.force_authenticate(self.other)
        self.assertEqual(self.client.get("/api/orders/submitted/").data, [])

    def test_anonymous_cannot_submit_or_read_history(self):
        self.assertEqual(self.client.post(f"{self.url}42/submit/", {}, format="json").status_code, 401)
        self.assertEqual(self.client.get("/api/orders/submitted/").status_code, 401)

    def test_submit_rejects_payload_that_attempts_to_override_status(self):
        self.client.force_authenticate(self.user)
        draft_id = self.client.post(self.url, {"service_id": self.service.pk}, format="json").data["id"]
        response = self.client.post(
            f"{self.url}{draft_id}/submit/", {"status": "submitted"}, format="json"
        )
        self.assertEqual(response.status_code, 400)
        self.assertEqual(ServiceOrder.objects.get(pk=draft_id).status, "draft")
