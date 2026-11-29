
from django.contrib.auth import authenticate, get_user_model
from django.test import TestCase
from django.urls import reverse
from rest_framework.test import APIClient
from .email_verification import create_email_verification_token
from django.core import mail
from django.utils import timezone
from django.conf import settings
from django.core.cache import cache
from django.test import override_settings
from unittest.mock import patch
from rest_framework.throttling import ScopedRateThrottle
from datetime import datetime, timedelta
from django.contrib.auth.tokens import default_token_generator
from django.utils.encoding import force_bytes
from django.utils.http import urlsafe_base64_encode
from django.db import IntegrityError, transaction
from .models import SocialIdentity
from .google_identity import (
    verify_google_identity,
    GoogleIdentityError,
)
from .social_accounts import (
    resolve_google_user,
    SocialAccountConflict,
    SocialAccountDisabled,
)

import hashlib
import time
import jwt

from types import SimpleNamespace
from cryptography.hazmat.primitives.asymmetric import rsa

from .apple_identity import (
    verify_apple_identity,
    AppleIdentityError,
    AppleIdentityUnavailable,
)
from .models import AppleSignInChallenge


from concurrent.futures import ThreadPoolExecutor
from threading import Barrier

from django.db import (
    connection,
    connections,
    close_old_connections,
)
from django.test import TransactionTestCase

from .apple_challenges import (
    create_apple_sign_in_challenge,
    complete_apple_sign_in,
    AppleChallengeInvalid,
)

from io import StringIO
from django.core.management import call_command

from google.auth.exceptions import TransportError

from .google_identity import (
    GoogleIdentityUnavailable,
)


from jwt.exceptions import PyJWKClientConnectionError






User = get_user_model()


class UserAuthenticationTests(TestCase):

    @classmethod
    def setUpTestData(cls):
        cls.user = User.objects.create_user(
            email="customer@example.com",
            password="TestPassword-2026!"
        )

    def test_login_with_correct_password(self):
        user = authenticate(
            email="customer@example.com",
            password="TestPassword-2026!"
        )
        self.assertIsNotNone(user)

    def test_login_with_wrong_password(self):
        user = authenticate(
            email="customer@example.com",
            password="WrongPassword"
        )
        self.assertIsNone(user)

    def test_password_is_hashed(self):
        self.assertNotEqual(
            self.user.password,
            "TestPassword-2026!"
        )
        self.assertTrue(
            self.user.check_password("TestPassword-2026!")
        )

    def test_customer_has_no_admin_permissions(self):
        self.assertFalse(self.user.is_staff)
        self.assertFalse(self.user.is_superuser)


class UserProfileAPITests(TestCase):

    @classmethod
    def setUpTestData(cls):
        cls.user = User.objects.create_user(
            email="customer@example.invalid",
            password="TestPassword-2026!",
            first_name="Test",
        )

        cls.other_user = User.objects.create_user(
            email="another@example.invalid",
            password="TestPassword-2026!",
        )

    def setUp(self):
        self.client = APIClient()
        self.url = reverse("accounts-me")

    def test_anonymous_user_cannot_access_profile(self):
        response = self.client.get(self.url)

        self.assertIn(response.status_code, [401, 403])

    def test_authenticated_user_can_view_profile(self):
        self.client.force_authenticate(user=self.user)

        response = self.client.get(self.url)

        self.assertEqual(response.status_code, 200)
        self.assertEqual(
            response.data["email"],
            self.user.email,
        )

    def test_user_receives_only_own_profile(self):
        self.client.force_authenticate(user=self.other_user)

        response = self.client.get(self.url)

        self.assertEqual(response.status_code, 200)
        self.assertEqual(
            response.data["email"],
            self.other_user.email,
        )
        self.assertNotEqual(
            response.data["email"],
            self.user.email,
        )

    def test_sensitive_fields_are_not_exposed(self):
        self.client.force_authenticate(user=self.user)

        response = self.client.get(self.url)

        self.assertEqual(response.status_code, 200)
        self.assertEqual(
            set(response.data.keys()),
            {"id", "email", "first_name", "last_name"},
        )


class JWTAuthenticationAPITests(TestCase):

    @classmethod
    def setUpTestData(cls):
        cls.user = User.objects.create_user(
            email="jwt-customer@example.invalid",
            password="TestPassword-2026!",
        )
        # Confirm email for JWT tests
        cls.user.email_verified_at = timezone.now()
        cls.user.save(update_fields=["email_verified_at"])

    def setUp(self):
        self.client = APIClient()
        self.login_url = reverse("accounts-token")
        self.refresh_url = reverse("accounts-token-refresh")
        self.profile_url = reverse("accounts-me")

    def get_tokens(self):
        response = self.client.post(
            self.login_url,
            {
                "email": self.user.email,
                "password": "TestPassword-2026!",
            },
            format="json",
        )

        self.assertEqual(response.status_code, 200)
        self.assertIn("access", response.data)
        self.assertIn("refresh", response.data)

        return response.data

    def test_valid_login_returns_tokens(self):
        tokens = self.get_tokens()

        self.assertTrue(tokens["access"])
        self.assertTrue(tokens["refresh"])

    def test_wrong_password_is_rejected(self):
        response = self.client.post(
            self.login_url,
            {
                "email": self.user.email,
                "password": "WrongPassword",
            },
            format="json",
        )

        self.assertEqual(response.status_code, 401)

    def test_access_token_allows_profile_access(self):
        tokens = self.get_tokens()

        self.client.credentials(
            HTTP_AUTHORIZATION=f"Bearer {tokens['access']}"
        )

        response = self.client.get(self.profile_url)

        self.assertEqual(response.status_code, 200)
        self.assertEqual(
            response.data["email"],
            self.user.email,
        )

    def test_refresh_token_returns_new_access_token(self):
        tokens = self.get_tokens()

        response = self.client.post(
            self.refresh_url,
            {"refresh": tokens["refresh"]},
            format="json",
        )

        self.assertEqual(response.status_code, 200)
        self.assertIn("access", response.data)
        self.assertTrue(response.data["access"])


class JWTLogoutAPITests(TestCase):

    @classmethod
    def setUpTestData(cls):
        cls.user = User.objects.create_user(
            email="logout-user@example.invalid",
            password="TestPassword-2026!",
        )

        cls.other_user = User.objects.create_user(
            email="logout-other@example.invalid",
            password="TestPassword-2026!",
        )
       # Confirm both users' emails
        for user in (cls.user, cls.other_user):
            user.email_verified_at = timezone.now()
            user.save(update_fields=["email_verified_at"])

    def setUp(self):
        self.client = APIClient()
        self.login_url = reverse("accounts-token")
        self.refresh_url = reverse("accounts-token-refresh")
        self.logout_url = reverse("accounts-logout")

    def get_tokens(self, user):
        response = self.client.post(
            self.login_url,
            {
                "email": user.email,
                "password": "TestPassword-2026!",
            },
            format="json",
        )

        self.assertEqual(response.status_code, 200)
        return response.data

    def test_logout_blacklists_refresh_token(self):
        tokens = self.get_tokens(self.user)

        self.client.credentials(
            HTTP_AUTHORIZATION=f"Bearer {tokens['access']}"
        )

        response = self.client.post(
            self.logout_url,
            {"refresh": tokens["refresh"]},
            format="json",
        )

        self.assertEqual(response.status_code, 204)

        refresh_response = self.client.post(
            self.refresh_url,
            {"refresh": tokens["refresh"]},
            format="json",
        )

        self.assertEqual(refresh_response.status_code, 401)

    def test_anonymous_logout_is_rejected(self):
        tokens = self.get_tokens(self.user)

        response = self.client.post(
            self.logout_url,
            {"refresh": tokens["refresh"]},
            format="json",
        )

        self.assertEqual(response.status_code, 401)

    def test_cannot_logout_another_users_token(self):
        user_tokens = self.get_tokens(self.user)
        other_tokens = self.get_tokens(self.other_user)

        self.client.credentials(
            HTTP_AUTHORIZATION=f"Bearer {user_tokens['access']}"
        )

        response = self.client.post(
            self.logout_url,
            {"refresh": other_tokens["refresh"]},
            format="json",
        )

        self.assertEqual(response.status_code, 400)

        refresh_response = self.client.post(
            self.refresh_url,
            {"refresh": other_tokens["refresh"]},
            format="json",
        )

        self.assertEqual(refresh_response.status_code, 200)

    def test_invalid_refresh_token_is_rejected(self):
        tokens = self.get_tokens(self.user)

        self.client.credentials(
            HTTP_AUTHORIZATION=f"Bearer {tokens['access']}"
        )

        response = self.client.post(
            self.logout_url,
            {"refresh": "invalid-token"},
            format="json",
        )

        self.assertEqual(response.status_code, 400)



class JWTTokenRotationTests(TestCase):

    @classmethod
    def setUpTestData(cls):
        cls.user = User.objects.create_user(
            email="rotation-test@example.invalid",
            password="TestPassword-2026!",
        )
         # Confirm email for token rotation tests
        cls.user.email_verified_at = timezone.now()
        cls.user.save(update_fields=["email_verified_at"])

    def setUp(self):
        self.client = APIClient()
        self.login_url = reverse("accounts-token")
        self.refresh_url = reverse("accounts-token-refresh")

    def test_refresh_token_rotation_and_blacklisting(self):
        # Step 1: Login and obtain the original refresh token
        login_response = self.client.post(
            self.login_url,
            {
                "email": self.user.email,
                "password": "TestPassword-2026!",
            },
            format="json",
        )

        self.assertEqual(login_response.status_code, 200)

        old_refresh = login_response.data["refresh"]

        # Step 2: Rotate the refresh token
        rotate_response = self.client.post(
            self.refresh_url,
            {"refresh": old_refresh},
            format="json",
        )

        self.assertEqual(rotate_response.status_code, 200)
        self.assertIn("access", rotate_response.data)
        self.assertIn("refresh", rotate_response.data)

        new_refresh = rotate_response.data["refresh"]

        self.assertNotEqual(old_refresh, new_refresh)

        # Step 3: Old refresh token must be rejected
        old_token_response = self.client.post(
            self.refresh_url,
            {"refresh": old_refresh},
            format="json",
        )

        self.assertEqual(old_token_response.status_code, 401)

        # Step 4: New refresh token must still work
        new_token_response = self.client.post(
            self.refresh_url,
            {"refresh": new_refresh},
            format="json",
        )

        self.assertEqual(new_token_response.status_code, 200)
        self.assertIn("access", new_token_response.data)


class EmailVerificationAPITests(TestCase):

    def setUp(self):
        self.client = APIClient()
        self.user = User.objects.create_user(
            email="verify@example.invalid",
            password="TestPassword-2026!",
        )
        self.url = reverse("accounts-verify-email")

    def test_new_user_email_is_unverified(self):
        self.assertIsNone(self.user.email_verified_at)

    def test_valid_token_verifies_email(self):
        token = create_email_verification_token(self.user)

        response = self.client.post(
            self.url,
            {"token": token},
            format="json",
        )

        self.assertEqual(response.status_code, 200)

        self.user.refresh_from_db()
        self.assertIsNotNone(self.user.email_verified_at)

    def test_invalid_token_is_rejected(self):
        response = self.client.post(
            self.url,
            {"token": "invalid-token"},
            format="json",
        )

        self.assertEqual(response.status_code, 400)

    def test_token_cannot_be_reused(self):
        token = create_email_verification_token(self.user)

        first_response = self.client.post(
            self.url,
            {"token": token},
            format="json",
        )

        second_response = self.client.post(
            self.url,
            {"token": token},
            format="json",
        )

        self.assertEqual(first_response.status_code, 200)
        self.assertEqual(second_response.status_code, 400)

    def test_token_is_rejected_after_email_change(self):
        token = create_email_verification_token(self.user)

        self.user.email = "changed@example.invalid"
        self.user.save(update_fields=["email"])

        response = self.client.post(
            self.url,
            {"token": token},
            format="json",
        )

        self.assertEqual(response.status_code, 400)


class UserRegistrationAPITests(TestCase):

    def setUp(self):
        self.client = APIClient()
        self.url = reverse("accounts-register")

        self.payload = {
            "email": "new-customer@example.invalid",
            "password": "StrongTestPassword-2026!",
            "first_name": "Test",
        }

    def test_registration_creates_unverified_user(self):
        with self.captureOnCommitCallbacks(execute=True):
            response = self.client.post(
                self.url, self.payload, format="json"
            )

        self.assertEqual(response.status_code, 201)

        user = User.objects.get(
            email=self.payload["email"]
        )

        self.assertIsNone(user.email_verified_at)
        self.assertTrue(
            user.check_password(self.payload["password"])
        )
        self.assertFalse(user.is_staff)
        self.assertFalse(user.is_superuser)
        self.assertNotIn("password", response.data)
        self.assertNotIn("access", response.data)

    def test_registration_sends_verification_email(self):
        with self.captureOnCommitCallbacks(execute=True):
            response = self.client.post(
                self.url, self.payload, format="json"
            )

        self.assertEqual(response.status_code, 201)
        self.assertEqual(len(mail.outbox), 1)
        self.assertEqual(
            mail.outbox[0].to,
            [self.payload["email"]],
        )

        token = (
            mail.outbox[0].body
            .split("Verification token: ", 1)[1]
            .splitlines()[0]
        )

        verify_response = self.client.post(
            reverse("accounts-verify-email"),
            {"token": token},
            format="json",
        )

        self.assertEqual(verify_response.status_code, 200)

        user = User.objects.get(
            email=self.payload["email"]
        )
        self.assertIsNotNone(user.email_verified_at)

    def test_duplicate_email_is_rejected(self):
        User.objects.create_user(
            email=self.payload["email"],
            password="StrongTestPassword-2026!",
        )

        duplicate = {
            **self.payload,
            "email": "NEW-CUSTOMER@example.invalid",
        }

        response = self.client.post(
            self.url, duplicate, format="json"
        )

        self.assertEqual(response.status_code, 400)
        self.assertEqual(User.objects.count(), 1)

    def test_weak_password_is_rejected(self):
        payload = {
            **self.payload,
            "password": "123",
        }

        response = self.client.post(
            self.url, payload, format="json"
        )

        self.assertEqual(response.status_code, 400)
        self.assertFalse(
            User.objects.filter(
                email=self.payload["email"]
            ).exists()
        )


class JWTEmailVerificationGateTests(TestCase):

    def setUp(self):
        self.client = APIClient()

        self.user = User.objects.create_user(
            email="gate-test@example.invalid",
            password="StrongTestPassword-2026!",
        )

        self.login_url = reverse("accounts-token")
        self.refresh_url = reverse("accounts-token-refresh")
        self.profile_url = reverse("accounts-me")
        self.verify_url = reverse("accounts-verify-email")

    def login(self):
        return self.client.post(
            self.login_url,
            {
                "email": self.user.email,
                "password": "StrongTestPassword-2026!",
            },
            format="json",
        )

    def verify_user(self):
        self.user.email_verified_at = timezone.now()
        self.user.save(update_fields=["email_verified_at"])

    def test_unverified_user_cannot_login(self):
        response = self.login()

        self.assertEqual(response.status_code, 401)
        self.assertNotIn("access", response.data)
        self.assertNotIn("refresh", response.data)

    def test_verified_user_can_login(self):
        self.verify_user()

        response = self.login()

        self.assertEqual(response.status_code, 200)
        self.assertIn("access", response.data)
        self.assertIn("refresh", response.data)

    def test_access_token_rejected_if_email_unverified(self):
        self.verify_user()

        login_response = self.login()
        self.assertEqual(login_response.status_code, 200)

        access = login_response.data["access"]

        self.user.email_verified_at = None
        self.user.save(update_fields=["email_verified_at"])

        self.client.credentials(
            HTTP_AUTHORIZATION=f"Bearer {access}"
        )

        response = self.client.get(self.profile_url)

        self.assertEqual(response.status_code, 401)

    def test_refresh_token_rejected_if_email_unverified(self):
        self.verify_user()

        login_response = self.login()
        self.assertEqual(login_response.status_code, 200)

        refresh = login_response.data["refresh"]

        self.user.email_verified_at = None
        self.user.save(update_fields=["email_verified_at"])

        response = self.client.post(
            self.refresh_url,
            {"refresh": refresh},
            format="json",
        )

        self.assertEqual(response.status_code, 401)

    def test_login_after_email_verification(self):
        before = self.login()
        self.assertEqual(before.status_code, 401)

        token = create_email_verification_token(self.user)

        verification = self.client.post(
            self.verify_url,
            {"token": token},
            format="json",
        )

        self.assertEqual(verification.status_code, 200)

        after = self.login()

        self.assertEqual(after.status_code, 200)
        self.assertIn("access", after.data)


@patch.dict(
    ScopedRateThrottle.THROTTLE_RATES,
    {
        "login": "2/min",
        "email_verification": "2/min",
    },
)

class AuthenticationThrottleTests(TestCase):

    def setUp(self):
        cache.clear()
        self.client = APIClient()

    def tearDown(self):
        cache.clear()

    def test_login_rate_limit(self):
        url = reverse("accounts-token")
        payload = {
            "email": "unknown@example.invalid",
            "password": "WrongPassword-2026!",
        }

        for _ in range(2):
            response = self.client.post(
                url, payload, format="json"
            )
            self.assertEqual(response.status_code, 401)

        blocked = self.client.post(
            url, payload, format="json"
        )

        self.assertEqual(blocked.status_code, 429)

    def test_email_verification_rate_limit(self):
        url = reverse("accounts-verify-email")

        for _ in range(2):
            response = self.client.post(
                url,
                {"token": "invalid-token"},
                format="json",
            )
            self.assertEqual(response.status_code, 400)

        blocked = self.client.post(
            url,
            {"token": "invalid-token"},
            format="json",
        )

        self.assertEqual(blocked.status_code, 429)


class ResendEmailVerificationAPITests(TestCase):

    def setUp(self):
        cache.clear()
        self.client = APIClient()
        self.url = reverse("accounts-resend-verification")

        self.user = User.objects.create_user(
            email="resend@example.invalid",
            password="StrongTestPassword-2026!",
        )

    def tearDown(self):
        cache.clear()

    def test_resend_sends_verification_email(self):
        with self.captureOnCommitCallbacks(execute=True):
            response = self.client.post(
                self.url,
                {"email": self.user.email},
                format="json",
            )

        self.assertEqual(response.status_code, 200)
        self.assertEqual(len(mail.outbox), 1)
        self.assertEqual(
            mail.outbox[0].to,
            [self.user.email],
        )

        token = (
            mail.outbox[0].body
            .split("Verification token: ", 1)[1]
            .splitlines()[0]
        )

        verify_response = self.client.post(
            reverse("accounts-verify-email"),
            {"token": token},
            format="json",
        )

        self.assertEqual(verify_response.status_code, 200)

        self.user.refresh_from_db()
        self.assertIsNotNone(self.user.email_verified_at)

    def test_unknown_email_does_not_send_mail(self):
        response = self.client.post(
            self.url,
            {"email": "unknown@example.invalid"},
            format="json",
        )

        self.assertEqual(response.status_code, 200)
        self.assertEqual(len(mail.outbox), 0)

    def test_verified_email_does_not_send_mail(self):
        self.user.email_verified_at = timezone.now()
        self.user.save(update_fields=["email_verified_at"])

        response = self.client.post(
            self.url,
            {"email": self.user.email},
            format="json",
        )

        self.assertEqual(response.status_code, 200)
        self.assertEqual(len(mail.outbox), 0)

    def test_inactive_user_does_not_receive_mail(self):
        self.user.is_active = False
        self.user.save(update_fields=["is_active"])

        response = self.client.post(
            self.url,
            {"email": self.user.email},
            format="json",
        )

        self.assertEqual(response.status_code, 200)
        self.assertEqual(len(mail.outbox), 0)

    def test_invalid_email_is_rejected(self):
        response = self.client.post(
            self.url,
            {"email": "not-an-email"},
            format="json",
        )

        self.assertEqual(response.status_code, 400)
        self.assertEqual(len(mail.outbox), 0)



class PasswordResetAPITests(TestCase):

    def setUp(self):
        cache.clear()
        self.client = APIClient()

        self.user = User.objects.create_user(
            email="reset-test@example.invalid",
            password="OldStrongPassword-2026!",
        )
        self.user.email_verified_at = timezone.now()
        self.user.save(update_fields=["email_verified_at"])

        self.request_url = reverse(
            "accounts-password-reset-request"
        )
        self.confirm_url = reverse(
            "accounts-password-reset-confirm"
        )

    def tearDown(self):
        cache.clear()

    def request_reset(self, email):
        with self.captureOnCommitCallbacks(execute=True):
            return self.client.post(
                self.request_url,
                {"email": email},
                format="json",
            )

    def get_reset_details(self):
        response = self.request_reset(self.user.email)
        self.assertEqual(response.status_code, 200)
        self.assertEqual(len(mail.outbox), 1)

        body = mail.outbox[0].body

        uid = body.split("Reset UID: ", 1)[1].splitlines()[0]
        token = body.split("Reset token: ", 1)[1].splitlines()[0]

        return uid, token

    def confirm_reset(self, uid, token, password):
        return self.client.post(
            self.confirm_url,
            {
                "uid": uid,
                "token": token,
                "new_password": password,
                "confirm_password": password,
            },
            format="json",
        )

    def test_reset_email_is_sent(self):
        response = self.request_reset(self.user.email)

        self.assertEqual(response.status_code, 200)
        self.assertEqual(len(mail.outbox), 1)
        self.assertEqual(
            mail.outbox[0].to,
            [self.user.email],
        )
        self.assertNotIn("token", response.data)

    def test_unknown_email_does_not_send_mail(self):
        response = self.request_reset(
            "unknown@example.invalid"
        )

        self.assertEqual(response.status_code, 200)
        self.assertEqual(len(mail.outbox), 0)

    def test_unverified_account_does_not_receive_reset(self):
        self.user.email_verified_at = None
        self.user.save(update_fields=["email_verified_at"])

        response = self.request_reset(self.user.email)

        self.assertEqual(response.status_code, 200)
        self.assertEqual(len(mail.outbox), 0)

    def test_valid_reset_and_token_reuse_rejected(self):
        uid, token = self.get_reset_details()

        response = self.confirm_reset(
            uid, token, "NewStrongPassword-2026!"
        )

        self.assertEqual(response.status_code, 200)

        self.user.refresh_from_db()
        self.assertTrue(
            self.user.check_password(
                "NewStrongPassword-2026!"
            )
        )
        self.assertFalse(
            self.user.check_password(
                "OldStrongPassword-2026!"
            )
        )

        reused = self.confirm_reset(
            uid, token, "AnotherStrongPassword-2026!"
        )

        self.assertEqual(reused.status_code, 400)

    def test_weak_password_is_rejected(self):
        uid, token = self.get_reset_details()

        response = self.confirm_reset(
            uid, token, "123"
        )

        self.assertEqual(response.status_code, 400)

        self.user.refresh_from_db()
        self.assertTrue(
            self.user.check_password(
                "OldStrongPassword-2026!"
            )
        )

    def test_invalid_reset_token_is_rejected(self):
        uid, _ = self.get_reset_details()

        response = self.confirm_reset(
            uid,
            "invalid-token",
            "NewStrongPassword-2026!",
        )

        self.assertEqual(response.status_code, 400)

    def test_old_jwt_tokens_rejected_after_reset(self):
        login = self.client.post(
            reverse("accounts-token"),
            {
                "email": self.user.email,
                "password": "OldStrongPassword-2026!",
            },
            format="json",
        )

        self.assertEqual(login.status_code, 200)

        old_access = login.data["access"]
        old_refresh = login.data["refresh"]

        uid, token = self.get_reset_details()

        reset = self.confirm_reset(
            uid, token, "NewStrongPassword-2026!"
        )
        self.assertEqual(reset.status_code, 200)

        self.client.credentials(
            HTTP_AUTHORIZATION=f"Bearer {old_access}"
        )

        profile = self.client.get(
            reverse("accounts-me")
        )
        self.assertEqual(profile.status_code, 401)

        self.client.credentials()

        refresh = self.client.post(
            reverse("accounts-token-refresh"),
            {"refresh": old_refresh},
            format="json",
        )
        self.assertEqual(refresh.status_code, 401)


class PasswordResetSecurityTests(TestCase):

    def setUp(self):
        cache.clear()
        self.client = APIClient()

        self.user = User.objects.create_user(
            email="reset-security@example.invalid",
            password="OldStrongPassword-2026!",
        )
        self.user.email_verified_at = timezone.now()
        self.user.save(update_fields=["email_verified_at"])

        self.confirm_url = reverse(
            "accounts-password-reset-confirm"
        )
        self.login_url = reverse("accounts-token")

    def tearDown(self):
        cache.clear()

    def get_reset_details(self):
        uid = urlsafe_base64_encode(
            force_bytes(self.user.pk)
        )
        token = default_token_generator.make_token(
            self.user
        )
        return uid, token

    def submit_reset(
        self,
        uid,
        token,
        password="NewStrongPassword-2026!",
        confirmation=None,
    ):
        return self.client.post(
            self.confirm_url,
            {
                "uid": uid,
                "token": token,
                "new_password": password,
                "confirm_password": (
                    confirmation
                    if confirmation is not None
                    else password
                ),
            },
            format="json",
        )

    def test_expired_reset_token_is_rejected(self):
        old_time = datetime.now() - timedelta(hours=2)

        with patch.object(
            default_token_generator,
            "_now",
            return_value=old_time,
        ):
            token = default_token_generator.make_token(
                self.user
            )

        uid = urlsafe_base64_encode(
            force_bytes(self.user.pk)
        )

        response = self.submit_reset(uid, token)

        self.assertEqual(response.status_code, 400)
        self.user.refresh_from_db()
        self.assertTrue(
            self.user.check_password(
                "OldStrongPassword-2026!"
            )
        )

    def test_inactive_account_cannot_reset_password(self):
        uid, token = self.get_reset_details()

        self.user.is_active = False
        self.user.save(update_fields=["is_active"])

        response = self.submit_reset(uid, token)

        self.assertEqual(response.status_code, 400)

    def test_mismatched_passwords_are_rejected(self):
        uid, token = self.get_reset_details()

        response = self.submit_reset(
            uid,
            token,
            confirmation="DifferentPassword-2026!",
        )

        self.assertEqual(response.status_code, 400)

    def test_new_password_login_and_old_password_rejection(self):
        uid, token = self.get_reset_details()

        response = self.submit_reset(uid, token)
        self.assertEqual(response.status_code, 200)

        old_login = self.client.post(
            self.login_url,
            {
                "email": self.user.email,
                "password": "OldStrongPassword-2026!",
            },
            format="json",
        )

        self.assertEqual(old_login.status_code, 401)

        new_login = self.client.post(
            self.login_url,
            {
                "email": self.user.email,
                "password": "NewStrongPassword-2026!",
            },
            format="json",
        )

        self.assertEqual(new_login.status_code, 200)
        self.assertIn("access", new_login.data)


class SocialIdentityModelTests(TestCase):

    @classmethod
    def setUpTestData(cls):
        cls.user = User.objects.create_user(
            email="social-one@example.invalid",
            password=None,
        )

        cls.other_user = User.objects.create_user(
            email="social-two@example.invalid",
            password=None,
        )

    def test_user_can_link_google_and_apple(self):
        SocialIdentity.objects.create(
            user=self.user,
            provider=SocialIdentity.Provider.GOOGLE,
            subject="google-user-123",
        )

        SocialIdentity.objects.create(
            user=self.user,
            provider=SocialIdentity.Provider.APPLE,
            subject="apple-user-456",
        )

        self.assertEqual(
            self.user.social_identities.count(),
            2,
        )

    def test_same_social_identity_cannot_be_shared(self):
        SocialIdentity.objects.create(
            user=self.user,
            provider=SocialIdentity.Provider.GOOGLE,
            subject="google-user-123",
        )

        with self.assertRaises(IntegrityError):
            with transaction.atomic():
                SocialIdentity.objects.create(
                    user=self.other_user,
                    provider=SocialIdentity.Provider.GOOGLE,
                    subject="google-user-123",
                )

    def test_user_cannot_link_two_google_accounts(self):
        SocialIdentity.objects.create(
            user=self.user,
            provider=SocialIdentity.Provider.GOOGLE,
            subject="google-user-123",
        )

        with self.assertRaises(IntegrityError):
            with transaction.atomic():
                SocialIdentity.objects.create(
                    user=self.user,
                    provider=SocialIdentity.Provider.GOOGLE,
                    subject="google-user-789",
                )

    def test_same_subject_allowed_for_different_providers(self):
        SocialIdentity.objects.create(
            user=self.user,
            provider=SocialIdentity.Provider.GOOGLE,
            subject="shared-subject",
        )

        SocialIdentity.objects.create(
            user=self.other_user,
            provider=SocialIdentity.Provider.APPLE,
            subject="shared-subject",
        )

        self.assertEqual(
            SocialIdentity.objects.count(),
            2,
        )



@override_settings(
    GOOGLE_OAUTH_CLIENT_ID="test-client-id.apps.googleusercontent.com"
)
class GoogleIdentityVerificationTests(TestCase):

    def valid_claims(self):
        return {
            "iss": "https://accounts.google.com",
            "aud": "test-client-id.apps.googleusercontent.com",
            "sub": "google-subject-123",
            "email": "Customer@Example.com",
            "email_verified": True,
        }

    @patch(
        "accounts.google_identity.id_token.verify_oauth2_token"
    )
    def test_valid_google_identity(self, mock_verify):
        mock_verify.return_value = self.valid_claims()

        identity = verify_google_identity(
            "dummy-google-id-token-for-tests"
        )

        self.assertEqual(
            identity["subject"],
            "google-subject-123",
        )
        self.assertEqual(
            identity["email"],
            "customer@example.com",
        )
        self.assertEqual(
            mock_verify.call_args.kwargs["audience"],
            "test-client-id.apps.googleusercontent.com",
        )

    @patch(
        "accounts.google_identity.id_token.verify_oauth2_token"
    )
    def test_invalid_signature_is_rejected(self, mock_verify):
        mock_verify.side_effect = ValueError(
            "Invalid signature"
        )

        with self.assertRaises(GoogleIdentityError):
            verify_google_identity(
                "dummy-google-id-token-for-tests"
            )

    @patch(
        "accounts.google_identity.id_token.verify_oauth2_token"
    )
    def test_wrong_audience_is_rejected(self, mock_verify):
        claims = self.valid_claims()
        claims["aud"] = "another-application"
        mock_verify.return_value = claims

        with self.assertRaises(GoogleIdentityError):
            verify_google_identity(
                "dummy-google-id-token-for-tests"
            )

    @patch(
        "accounts.google_identity.id_token.verify_oauth2_token"
    )
    def test_unverified_email_is_rejected(self, mock_verify):
        claims = self.valid_claims()
        claims["email_verified"] = False
        mock_verify.return_value = claims

        with self.assertRaises(GoogleIdentityError):
            verify_google_identity(
                "dummy-google-id-token-for-tests"
            )

    @patch(
        "accounts.google_identity.id_token.verify_oauth2_token"
    )
    def test_missing_subject_is_rejected(self, mock_verify):
        claims = self.valid_claims()
        claims["sub"] = ""
        mock_verify.return_value = claims

        with self.assertRaises(GoogleIdentityError):
            verify_google_identity(
                "dummy-google-id-token-for-tests"
            )

    @override_settings(GOOGLE_OAUTH_CLIENT_ID="")
    def test_missing_client_configuration_is_rejected(self):
        with self.assertRaises(GoogleIdentityError):
            verify_google_identity(
                "dummy-google-id-token-for-tests"
            )



class GoogleAccountResolutionTests(TestCase):

    def google_identity(
        self,
        subject="google-subject-123",
        email="customer@gmail.com",
    ):
        return {
            "subject": subject,
            "email": email,
        }

    def test_new_google_user_is_created(self):
        identity = self.google_identity()

        user = resolve_google_user(identity)

        self.assertEqual(user.email, "customer@gmail.com")
        self.assertFalse(user.has_usable_password())
        self.assertFalse(user.is_staff)
        self.assertFalse(user.is_superuser)
        self.assertIsNotNone(user.email_verified_at)

        self.assertTrue(
            SocialIdentity.objects.filter(
                user=user,
                provider="google",
                subject="google-subject-123",
            ).exists()
        )

    def test_existing_google_identity_reuses_user(self):
        identity = self.google_identity()

        first_user = resolve_google_user(identity)
        second_user = resolve_google_user(identity)

        self.assertEqual(first_user.pk, second_user.pk)
        self.assertEqual(User.objects.count(), 1)
        self.assertEqual(
            SocialIdentity.objects.count(), 1
        )

    def test_existing_email_is_not_auto_linked(self):
        existing_user = User.objects.create_user(
            email="customer@gmail.com",
            password="StrongTestPassword-2026!",
        )

        with self.assertRaises(SocialAccountConflict):
            resolve_google_user(self.google_identity())

        self.assertEqual(User.objects.count(), 1)
        self.assertEqual(
            existing_user.social_identities.count(), 0
        )

    def test_external_email_requires_confirmation(self):
        user = resolve_google_user(
            self.google_identity(
                email="customer@example.com"
            )
        )

        self.assertIsNone(user.email_verified_at)
        self.assertFalse(user.has_usable_password())

    def test_disabled_linked_user_is_rejected(self):
        identity = self.google_identity()
        user = resolve_google_user(identity)

        user.is_active = False
        user.save(update_fields=["is_active"])

        with self.assertRaises(SocialAccountDisabled):
            resolve_google_user(identity)

        self.assertEqual(User.objects.count(), 1)



@override_settings(
    GOOGLE_OAUTH_CLIENT_ID="test-client-id.apps.googleusercontent.com"
)
class GoogleSignInAPITests(TestCase):

    def setUp(self):
        cache.clear()
        self.client = APIClient()
        self.url = reverse("accounts-google")
        self.test_token = "dummy-google-id-token-for-tests"

    def tearDown(self):
        cache.clear()

    def post_google(
        self,
        subject="google-subject-123",
        email="customer@gmail.com",
    ):
        identity = {
            "subject": subject,
            "email": email,
        }

        with patch(
            "accounts.views.verify_google_identity",
            return_value=identity,
        ) as mock_verify:
            response = self.client.post(
                self.url,
                {"id_token": self.test_token},
                format="json",
            )

            mock_verify.assert_called_once_with(
                self.test_token
            )

        return response

    def test_google_login_creates_user_and_issues_jwt(self):
        response = self.post_google()

        self.assertEqual(response.status_code, 200)
        self.assertIn("access", response.data)
        self.assertIn("refresh", response.data)

        user = User.objects.get(
            email="customer@gmail.com"
        )

        self.assertIsNotNone(user.email_verified_at)
        self.assertFalse(user.has_usable_password())

        self.client.credentials(
            HTTP_AUTHORIZATION=(
                f"Bearer {response.data['access']}"
            )
        )

        profile = self.client.get(
            reverse("accounts-me")
        )

        self.assertEqual(profile.status_code, 200)

    def test_existing_google_identity_reuses_user(self):
        first = self.post_google()
        second = self.post_google()

        self.assertEqual(first.status_code, 200)
        self.assertEqual(second.status_code, 200)

        self.assertEqual(
            first.data["user"]["id"],
            second.data["user"]["id"],
        )

        self.assertEqual(User.objects.count(), 1)
        self.assertEqual(
            SocialIdentity.objects.count(), 1
        )

    def test_existing_email_is_not_auto_linked(self):
        User.objects.create_user(
            email="customer@gmail.com",
            password="StrongTestPassword-2026!",
        )

        response = self.post_google()

        self.assertEqual(response.status_code, 409)
        self.assertNotIn("access", response.data)
        self.assertEqual(User.objects.count(), 1)
        self.assertEqual(
            SocialIdentity.objects.count(), 0
        )

    def test_invalid_google_token_is_rejected(self):
        with patch(
            "accounts.views.verify_google_identity",
            side_effect=GoogleIdentityError(
                "Invalid token"
            ),
        ):
            response = self.client.post(
                self.url,
                {"id_token": self.test_token},
                format="json",
            )

        self.assertEqual(response.status_code, 401)
        self.assertEqual(User.objects.count(), 0)

    def test_disabled_account_is_rejected(self):
        first = self.post_google()
        self.assertEqual(first.status_code, 200)

        user = User.objects.get(
            email="customer@gmail.com"
        )
        user.is_active = False
        user.save(update_fields=["is_active"])

        response = self.post_google()

        self.assertEqual(response.status_code, 403)
        self.assertNotIn("access", response.data)

    def test_external_email_requires_confirmation(self):
        with self.captureOnCommitCallbacks(
            execute=True
        ):
            response = self.post_google(
                email="customer@example.com"
            )

        self.assertEqual(response.status_code, 403)
        self.assertEqual(
            response.data["code"],
            "email_verification_required",
        )
        self.assertNotIn("access", response.data)

        user = User.objects.get(
            email="customer@example.com"
        )
        self.assertIsNone(user.email_verified_at)

        self.assertEqual(len(mail.outbox), 1)
        self.assertEqual(
            mail.outbox[0].to,
            [user.email],
        )

        user.email_verified_at = timezone.now()
        user.save(
            update_fields=["email_verified_at"]
        )

        second = self.post_google(
            email="customer@example.com"
        )

        self.assertEqual(second.status_code, 200)
        self.assertIn("access", second.data)

    def test_missing_google_token_is_rejected(self):
        response = self.client.post(
            self.url,
            {},
            format="json",
        )

        self.assertEqual(response.status_code, 400)
        self.assertEqual(User.objects.count(), 0)

    @override_settings(GOOGLE_OAUTH_CLIENT_ID="")
    def test_unconfigured_google_login_is_unavailable(self):
        response = self.client.post(
            self.url,
            {"id_token": self.test_token},
            format="json",
        )

        self.assertEqual(response.status_code, 503)
        self.assertEqual(User.objects.count(), 0)



@override_settings(
    APPLE_CLIENT_IDS=("com.example.khadamat",)
)
class AppleIdentityVerificationTests(TestCase):

    @classmethod
    def setUpClass(cls):
        super().setUpClass()

        cls.private_key = rsa.generate_private_key(
            public_exponent=65537,
            key_size=2048,
        )

        cls.other_key = rsa.generate_private_key(
            public_exponent=65537,
            key_size=2048,
        )

    def setUp(self):
        self.raw_nonce = (
            "test-server-generated-nonce-1234567890"
        )

    def make_token(self, signing_key=None, **overrides):
        now = int(time.time())

        claims = {
            "iss": "https://appleid.apple.com",
            "aud": "com.example.khadamat",
            "sub": "apple-subject-123",
            "iat": now,
            "exp": now + 300,
            "nonce": hashlib.sha256(
                self.raw_nonce.encode("utf-8")
            ).hexdigest(),
            "email": "Customer@Example.com",
            "email_verified": "true",
        }

        claims.update(overrides)

        return jwt.encode(
            claims,
            signing_key or self.private_key,
            algorithm="RS256",
            headers={"kid": "test-apple-key"},
        )

    def verify(self, token, nonce=None):
        with patch(
            "accounts.apple_identity."
            "_apple_jwks_client.get_signing_key_from_jwt",
            return_value=SimpleNamespace(
                key=self.private_key.public_key()
            ),
        ):
            return verify_apple_identity(
                token,
                self.raw_nonce if nonce is None else nonce,
            )

    def test_valid_apple_identity(self):
        token = self.make_token()

        identity = self.verify(token)

        self.assertEqual(
            identity["subject"],
            "apple-subject-123",
        )
        self.assertEqual(
            identity["email"],
            "customer@example.com",
        )

    def test_wrong_audience_is_rejected(self):
        token = self.make_token(
            aud="another-application"
        )

        with self.assertRaises(AppleIdentityError):
            self.verify(token)

    def test_wrong_issuer_is_rejected(self):
        token = self.make_token(
            iss="https://invalid.example.com"
        )

        with self.assertRaises(AppleIdentityError):
            self.verify(token)

    def test_expired_token_is_rejected(self):
        now = int(time.time())

        token = self.make_token(
            iat=now - 7200,
            exp=now - 3600,
        )

        with self.assertRaises(AppleIdentityError):
            self.verify(token)

    def test_wrong_nonce_is_rejected(self):
        token = self.make_token()

        with self.assertRaises(AppleIdentityError):
            self.verify(
                token,
                nonce="another-server-nonce-123456789",
            )

    def test_invalid_signature_is_rejected(self):
        token = self.make_token(
            signing_key=self.other_key
        )

        with self.assertRaises(AppleIdentityError):
            self.verify(token)

    def test_unverified_email_is_rejected(self):
        token = self.make_token(
            email_verified="false"
        )

        with self.assertRaises(AppleIdentityError):
            self.verify(token)

    def test_missing_email_is_supported(self):
        token = self.make_token(
            email=None,
            email_verified=None,
        )

        identity = self.verify(token)

        self.assertEqual(
            identity["subject"],
            "apple-subject-123",
        )
        self.assertIsNone(identity["email"])

    def test_missing_subject_is_rejected(self):
        token = self.make_token(sub="")

        with self.assertRaises(AppleIdentityError):
            self.verify(token)

    @override_settings(APPLE_CLIENT_IDS=())
    def test_missing_configuration_is_rejected(self):
        token = self.make_token()

        with self.assertRaises(
            AppleIdentityUnavailable
        ):
            self.verify(token)


@override_settings(
    APPLE_CLIENT_IDS=("com.example.khadamat",)
)
class AppleSignInChallengeAPITests(TestCase):

    def setUp(self):
        cache.clear()
        self.client = APIClient()
        self.url = reverse(
            "accounts-apple-challenge"
        )

    def tearDown(self):
        cache.clear()

    def create_challenge(self):
        return self.client.post(
            self.url,
            {},
            format="json",
        )

    def test_challenge_is_created(self):
        response = self.create_challenge()

        self.assertEqual(response.status_code, 201)
        self.assertEqual(response.data["expires_in"], 300)
        self.assertEqual(
            response["Cache-Control"],
            "no-store",
        )

        challenge = AppleSignInChallenge.objects.get(
            pk=response.data["challenge_id"]
        )

        expected_hash = hashlib.sha256(
            challenge.raw_nonce.encode("utf-8")
        ).hexdigest()

        self.assertEqual(
            response.data["nonce_sha256"],
            expected_hash,
        )

        self.assertNotIn(
            challenge.raw_nonce,
            str(response.data),
        )

    def test_two_requests_create_different_challenges(self):
        first = self.create_challenge()
        second = self.create_challenge()

        self.assertEqual(first.status_code, 201)
        self.assertEqual(second.status_code, 201)

        self.assertNotEqual(
            first.data["challenge_id"],
            second.data["challenge_id"],
        )

        self.assertNotEqual(
            first.data["nonce_sha256"],
            second.data["nonce_sha256"],
        )

        self.assertEqual(
            AppleSignInChallenge.objects.count(),
            2,
        )

    def test_new_challenge_is_usable(self):
        response = self.create_challenge()

        challenge = AppleSignInChallenge.objects.get(
            pk=response.data["challenge_id"]
        )

        self.assertTrue(challenge.is_usable())
        self.assertIsNone(challenge.consumed_at)

    def test_expired_challenge_is_not_usable(self):
        response = self.create_challenge()

        challenge = AppleSignInChallenge.objects.get(
            pk=response.data["challenge_id"]
        )

        challenge.expires_at = (
            timezone.now() - timedelta(seconds=1)
        )
        challenge.save(
            update_fields=["expires_at"]
        )

        self.assertFalse(challenge.is_usable())

    def test_consumed_challenge_is_not_usable(self):
        response = self.create_challenge()

        challenge = AppleSignInChallenge.objects.get(
            pk=response.data["challenge_id"]
        )

        challenge.consumed_at = timezone.now()
        challenge.save(
            update_fields=["consumed_at"]
        )

        self.assertFalse(challenge.is_usable())

    @override_settings(APPLE_CLIENT_IDS=())
    def test_unconfigured_apple_is_unavailable(self):
        response = self.create_challenge()

        self.assertEqual(response.status_code, 503)
        self.assertEqual(
            AppleSignInChallenge.objects.count(),
            0,
        )

    @patch.dict(
        ScopedRateThrottle.THROTTLE_RATES,
        {"apple_challenge": "2/min"},
    )
    def test_challenge_rate_limit(self):
        first = self.create_challenge()
        second = self.create_challenge()
        third = self.create_challenge()

        self.assertEqual(first.status_code, 201)
        self.assertEqual(second.status_code, 201)
        self.assertEqual(third.status_code, 429)



@override_settings(
    APPLE_CLIENT_IDS=("com.example.khadamat",)
)
class AppleSignInAPITests(TestCase):

    def setUp(self):
        cache.clear()
        self.client = APIClient()
        self.url = reverse("accounts-apple")
        self.challenge_url = reverse(
            "accounts-apple-challenge"
        )
        self.token = "dummy-apple-id-token-for-tests"

    def tearDown(self):
        cache.clear()

    def issue_challenge(self):
        response = self.client.post(
            self.challenge_url,
            {},
            format="json",
        )
        self.assertEqual(response.status_code, 201)
        return response.data["challenge_id"]

    def sign_in(self, challenge_id, identity=None):
        if identity is None:
            identity = {
                "subject": "apple-subject-123",
                "email": "apple-customer@example.com",
            }

        with patch(
            "accounts.apple_challenges.verify_apple_identity",
            return_value=identity,
        ) as mocked:
            response = self.client.post(
                self.url,
                {
                    "challenge_id": challenge_id,
                    "id_token": self.token,
                },
                format="json",
            )

        return response, mocked

    def test_new_apple_user_gets_jwt(self):
        challenge_id = self.issue_challenge()

        response, mocked = self.sign_in(challenge_id)

        self.assertEqual(response.status_code, 200)
        self.assertIn("access", response.data)
        self.assertIn("refresh", response.data)

        user = User.objects.get(
            email="apple-customer@example.com"
        )

        self.assertIsNotNone(user.email_verified_at)
        self.assertFalse(user.has_usable_password())

        challenge = AppleSignInChallenge.objects.get(
            pk=challenge_id
        )

        self.assertIsNotNone(challenge.consumed_at)

        mocked.assert_called_once_with(
            self.token,
            challenge.raw_nonce,
        )

        self.assertTrue(
            SocialIdentity.objects.filter(
                user=user,
                provider="apple",
                subject="apple-subject-123",
            ).exists()
        )

        self.client.credentials(
            HTTP_AUTHORIZATION=(
                f"Bearer {response.data['access']}"
            )
        )

        profile = self.client.get(
            reverse("accounts-me")
        )
        self.assertEqual(profile.status_code, 200)

    def test_consumed_challenge_cannot_be_reused(self):
        challenge_id = self.issue_challenge()

        first, _ = self.sign_in(challenge_id)
        second, mocked = self.sign_in(challenge_id)

        self.assertEqual(first.status_code, 200)
        self.assertEqual(second.status_code, 400)
        self.assertNotIn("access", second.data)
        mocked.assert_not_called()

    def test_linked_apple_user_can_sign_in_without_email(self):
        first_id = self.issue_challenge()
        first, _ = self.sign_in(first_id)

        second_id = self.issue_challenge()
        second, _ = self.sign_in(
            second_id,
            identity={
                "subject": "apple-subject-123",
                "email": None,
            },
        )

        self.assertEqual(first.status_code, 200)
        self.assertEqual(second.status_code, 200)
        self.assertEqual(
            first.data["user"]["id"],
            second.data["user"]["id"],
        )
        self.assertEqual(User.objects.count(), 1)

    def test_new_identity_without_email_is_rejected(self):
        challenge_id = self.issue_challenge()

        response, _ = self.sign_in(
            challenge_id,
            identity={
                "subject": "new-apple-subject",
                "email": None,
            },
        )

        self.assertEqual(response.status_code, 422)
        self.assertEqual(User.objects.count(), 0)

    def test_matching_email_is_not_auto_linked(self):
        User.objects.create_user(
            email="apple-customer@example.com",
            password="StrongTestPassword-2026!",
        )

        challenge_id = self.issue_challenge()
        response, _ = self.sign_in(challenge_id)

        self.assertEqual(response.status_code, 409)
        self.assertEqual(User.objects.count(), 1)
        self.assertEqual(
            SocialIdentity.objects.count(), 0
        )

    def test_disabled_account_is_rejected(self):
        first_id = self.issue_challenge()
        first, _ = self.sign_in(first_id)
        self.assertEqual(first.status_code, 200)

        user = User.objects.get(
            email="apple-customer@example.com"
        )
        user.is_active = False
        user.save(update_fields=["is_active"])

        second_id = self.issue_challenge()
        second, _ = self.sign_in(second_id)

        self.assertEqual(second.status_code, 403)
        self.assertNotIn("access", second.data)

    def test_expired_challenge_is_rejected(self):
        challenge_id = self.issue_challenge()

        challenge = AppleSignInChallenge.objects.get(
            pk=challenge_id
        )
        challenge.expires_at = (
            timezone.now() - timedelta(seconds=1)
        )
        challenge.save(update_fields=["expires_at"])

        response, mocked = self.sign_in(challenge_id)

        self.assertEqual(response.status_code, 400)
        mocked.assert_not_called()

    def test_invalid_apple_token_is_rejected(self):
        challenge_id = self.issue_challenge()

        with patch(
            "accounts.apple_challenges.verify_apple_identity",
            side_effect=AppleIdentityError("Invalid token"),
        ):
            response = self.client.post(
                self.url,
                {
                    "challenge_id": challenge_id,
                    "id_token": self.token,
                },
                format="json",
            )

        self.assertEqual(response.status_code, 401)
        self.assertEqual(User.objects.count(), 0)

        challenge = AppleSignInChallenge.objects.get(
            pk=challenge_id
        )
        self.assertTrue(challenge.is_usable())

    def test_unknown_challenge_is_rejected(self):
        response, mocked = self.sign_in(
            "00000000-0000-4000-8000-000000000001"
        )

        self.assertEqual(response.status_code, 400)
        mocked.assert_not_called()

    def test_missing_token_is_rejected(self):
        challenge_id = self.issue_challenge()

        response = self.client.post(
            self.url,
            {"challenge_id": challenge_id},
            format="json",
        )

        self.assertEqual(response.status_code, 400)

    @override_settings(APPLE_CLIENT_IDS=())
    def test_unconfigured_apple_login_is_unavailable(self):
        response = self.client.post(
            self.url,
            {
                "challenge_id": (
                    "00000000-0000-4000-8000-000000000001"
                ),
                "id_token": self.token,
            },
            format="json",
        )

        self.assertEqual(response.status_code, 503)



class AppleSignInConcurrencyTests(TransactionTestCase):

    def test_challenge_is_consumed_only_once(self):
        if connection.vendor != "postgresql":
            self.skipTest("PostgreSQL is required")

        challenge, _ = create_apple_sign_in_challenge()

        barrier = Barrier(2)

        verified_identity = {
            "subject": "concurrent-apple-subject",
            "email": "concurrent@example.com",
        }

        def fake_verify(token, expected_nonce):
            barrier.wait(timeout=20)
            return verified_identity

        def attempt_sign_in():
            close_old_connections()

            try:
                complete_apple_sign_in(
                    challenge.id,
                    "dummy-apple-id-token-for-tests",
                )
                return "success"

            except AppleChallengeInvalid:
                return "replay_rejected"

            finally:
                connections.close_all()

        with patch(
            "accounts.apple_challenges.verify_apple_identity",
            side_effect=fake_verify,
        ):
            with ThreadPoolExecutor(max_workers=2) as pool:
                futures = [
                    pool.submit(attempt_sign_in)
                    for _ in range(2)
                ]

                results = [
                    future.result(timeout=30)
                    for future in futures
                ]

        self.assertCountEqual(
            results,
            ["success", "replay_rejected"],
        )

        challenge.refresh_from_db()

        self.assertIsNotNone(challenge.consumed_at)
        self.assertEqual(User.objects.count(), 1)
        self.assertEqual(SocialIdentity.objects.count(), 1)



class AppleChallengeCleanupTests(TestCase):

    def test_old_expired_challenge_is_deleted(self):
        old_challenge = AppleSignInChallenge.objects.create(
            raw_nonce="old-expired-test-nonce",
            expires_at=(
                timezone.now() - timedelta(days=2)
            ),
        )

        recent_challenge = AppleSignInChallenge.objects.create(
            raw_nonce="recent-test-nonce",
            expires_at=(
                timezone.now() + timedelta(minutes=5)
            ),
        )

        output = StringIO()

        call_command(
            "cleanup_apple_challenges",
            stdout=output,
        )

        self.assertFalse(
            AppleSignInChallenge.objects.filter(
                pk=old_challenge.pk
            ).exists()
        )

        self.assertTrue(
            AppleSignInChallenge.objects.filter(
                pk=recent_challenge.pk
            ).exists()
        )

        self.assertIn("Deleted 1", output.getvalue())

    def test_dry_run_does_not_delete_records(self):
        challenge = AppleSignInChallenge.objects.create(
            raw_nonce="dry-run-test-nonce",
            expires_at=(
                timezone.now() - timedelta(days=2)
            ),
        )

        output = StringIO()

        call_command(
            "cleanup_apple_challenges",
            dry_run=True,
            stdout=output,
        )

        self.assertTrue(
            AppleSignInChallenge.objects.filter(
                pk=challenge.pk
            ).exists()
        )

        self.assertIn(
            "Would delete 1",
            output.getvalue(),
        )



@override_settings(
    GOOGLE_OAUTH_CLIENT_ID="test-client-id.apps.googleusercontent.com"
)
class GoogleSignInResilienceTests(TestCase):

    def setUp(self):
        cache.clear()
        self.client = APIClient()
        self.url = reverse("accounts-google")

    def tearDown(self):
        cache.clear()

    @patch(
        "accounts.google_identity.id_token.verify_oauth2_token",
        side_effect=TransportError("Network unavailable"),
    )
    def test_google_network_failure_is_unavailable(self, mocked):
        with self.assertRaises(GoogleIdentityUnavailable):
            verify_google_identity(
                "dummy-google-id-token-for-tests"
            )

    @patch(
        "accounts.views.verify_google_identity",
        side_effect=GoogleIdentityUnavailable(
            "Network unavailable"
        ),
    )
    def test_google_api_returns_503(self, mocked):
        response = self.client.post(
            self.url,
            {
                "id_token": "dummy-google-id-token-for-tests"
            },
            format="json",
        )

        self.assertEqual(response.status_code, 503)
        self.assertNotIn("access", response.data)
        self.assertEqual(User.objects.count(), 0)

    @patch(
        "accounts.google_identity.google_requests.Request"
    )
    @patch(
        "accounts.google_identity.id_token.verify_oauth2_token"
    )
    def test_google_key_request_has_timeout(
        self,
        mock_verify,
        mock_request_factory,
    ):
        mock_verify.return_value = {
            "iss": "https://accounts.google.com",
            "aud": "test-client-id.apps.googleusercontent.com",
            "sub": "google-test-subject",
            "email": "tester@gmail.com",
            "email_verified": True,
        }

        identity = verify_google_identity(
            "dummy-google-id-token-for-tests"
        )

        self.assertEqual(
            identity["subject"],
            "google-test-subject",
        )

        request_callback = mock_verify.call_args.args[1]

        request_callback(
            "https://www.googleapis.com/oauth2/v3/certs"
        )

        mock_request_factory.return_value.assert_called_once_with(
            "https://www.googleapis.com/oauth2/v3/certs",
            timeout=5,
        )



@override_settings(
    APPLE_CLIENT_IDS=("com.example.khadamat",)
)
class AppleSignInAvailabilityTests(TestCase):

    @patch(
        "accounts.apple_identity."
        "_apple_jwks_client.get_signing_key_from_jwt",
        side_effect=PyJWKClientConnectionError(
            "Apple public keys unavailable"
        ),
    )
    def test_apple_public_key_connection_failure(self, mocked):
        with self.assertRaises(AppleIdentityUnavailable):
            verify_apple_identity(
                "dummy-apple-id-token-for-tests",
                "server-generated-nonce-123456789",
            )
