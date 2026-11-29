"""New OTP-flow regression tests; the original 107 tests are not changed."""
import re
from datetime import timedelta

from django.core import mail
from django.test import TestCase, override_settings
from django.utils import timezone
from rest_framework.test import APIClient

from .email_code_model import EmailVerificationOTP
from .email_code import confirm_email_code


@override_settings(EMAIL_BACKEND='django.core.mail.backends.locmem.EmailBackend')
class ShortEmailCodeTests(TestCase):
    def setUp(self):
        self.client = APIClient(REMOTE_ADDR='192.0.2.180')
        self.email = 'otp-test-user@example.com'
        self.password = 'VeryStrongOtpTestPassword123!'

    def _register(self):
        response = self.client.post('/api/accounts/register-code/', {
            'email': self.email,
            'password': self.password,
        }, format='json')
        self.assertEqual(response.status_code, 201, response.data)
        self.assertEqual(len(mail.outbox), 1)
        m = re.search(r'code is: (\d{6})', mail.outbox[0].body)
        self.assertIsNotNone(m)
        return m.group(1)

    def test_registration_sends_six_digit_code_and_confirms_once(self):
        code = self._register()
        response = self.client.post('/api/accounts/verify-email-code/', {
            'email': self.email, 'code': code,
        }, format='json')
        self.assertEqual(response.status_code, 200)
        self.assertEqual(self.client.post('/api/accounts/verify-email-code/', {
            'email': self.email, 'code': code,
        }, format='json').status_code, 400)

    def test_wrong_code_capped_at_five_attempts(self):
        code = self._register()
        wrong = '000000' if code != '000000' else '000001'
        for _ in range(5):
            self.assertFalse(confirm_email_code(self.email, wrong))
        self.assertFalse(confirm_email_code(self.email, code))

    def test_code_expiry(self):
        code = self._register()
        row = EmailVerificationOTP.objects.get(user__email=self.email)
        row.expires_at = timezone.now() - timedelta(seconds=1)
        row.save(update_fields=['expires_at'])
        self.assertEqual(self.client.post('/api/accounts/verify-email-code/', {
            'email': self.email, 'code': code,
        }, format='json').status_code, 400)

    def test_resend_is_rate_limited_without_email_enumeration(self):
        self._register()
        for address in (self.email, 'unknown-email@example.com'):
            res = self.client.post('/api/accounts/resend-verification-code/', {
                'email': address,
            }, format='json')
            self.assertEqual(res.status_code, 200)
        self.assertEqual(len(mail.outbox), 1)  # 60s resend cooldown
