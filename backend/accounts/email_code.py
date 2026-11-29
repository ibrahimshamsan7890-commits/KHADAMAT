"""Short-lived, one-time email verification codes. Never log or return the code."""
import hashlib
import hmac
import secrets
from datetime import timedelta

from django.conf import settings
from django.contrib.auth import get_user_model
from django.core.mail import send_mail
from django.db import transaction
from django.utils import timezone

from .email_code_model import EmailVerificationOTP

CODE_TTL = timedelta(minutes=10)
RESEND_COOLDOWN = timedelta(seconds=60)
SEND_WINDOW = timedelta(hours=1)
MAX_SENDS_IN_WINDOW = 5
MAX_ATTEMPTS = 5


def _digest(user_id: int, salt: str, code: str) -> str:
    # HMAC with server-held secret, not a bare hash of a 6-digit value.
    data = f'email-otp-v1:{user_id}:{salt}:{code}'.encode('utf-8')
    return hmac.new(
        settings.SECRET_KEY.encode('utf-8'), data, hashlib.sha256
    ).hexdigest()


def send_email_code(user) -> bool:
    """Generate/store a fresh OTP and send it. False means a rate limit prevented a send.

    If SMTP fails, a retry via resend is possible after the cooldown period.
    """
    User = get_user_model()
    now = timezone.now()
    with transaction.atomic():
        user = User.objects.select_for_update().get(pk=user.pk)
        if not user.is_active or user.email_verified_at is not None:
            return False

        row = EmailVerificationOTP.objects.select_for_update().filter(user=user).first()
        if row is not None:
            if now - row.sent_at < RESEND_COOLDOWN:
                return False
            if now - row.window_started_at < SEND_WINDOW:
                if row.sent_in_window >= MAX_SENDS_IN_WINDOW:
                    return False
                count = row.sent_in_window + 1
                window_start = row.window_started_at
            else:
                count = 1
                window_start = now
        else:
            count = 1
            window_start = now

        code = f'{secrets.randbelow(1_000_000):06d}'
        salt = secrets.token_hex(16)
        if row is None:
            EmailVerificationOTP.objects.create(
                user=user, digest=_digest(user.pk, salt, code), salt=salt,
                expires_at=now + CODE_TTL, attempts=0, sent_at=now,
                window_started_at=window_start, sent_in_window=count,
            )
        else:
            row.digest = _digest(user.pk, salt, code)
            row.salt = salt
            row.expires_at = now + CODE_TTL
            row.attempts = 0
            row.sent_at = now
            row.window_started_at = window_start
            row.sent_in_window = count
            row.save(update_fields=[
                'digest', 'salt', 'expires_at', 'attempts', 'sent_at',
                'window_started_at', 'sent_in_window',
            ])

    send_mail(
        subject='KHADAMAT - Email confirmation code',
        message=(
            'Welcome to KHADAMAT.\n\n'
            f'Your confirmation code is: {code}\n'
            'The code expires in 10 minutes and can be used once.\n'
            'If you did not create this account, ignore this email.'
        ),
        from_email=settings.DEFAULT_FROM_EMAIL,
        recipient_list=[user.email],
        fail_silently=False,
    )
    return True


def confirm_email_code(email: str, code: str) -> bool:
    """Lock the account and consume the code atomically; cap wrong attempts."""
    if not isinstance(code, str) or len(code) != 6 or not code.isascii() or not code.isdigit():
        return False
    if not isinstance(email, str):
        return False
    User = get_user_model()
    with transaction.atomic():
        user = User.objects.select_for_update().filter(
            email__iexact=email.strip(), is_active=True,
        ).first()
        if user is None or user.email_verified_at is not None:
            return False
        row = EmailVerificationOTP.objects.select_for_update().filter(user=user).first()
        if row is None or timezone.now() >= row.expires_at or row.attempts >= MAX_ATTEMPTS:
            return False
        if not hmac.compare_digest(_digest(user.pk, row.salt, code), row.digest):
            row.attempts += 1
            row.save(update_fields=['attempts'])
            return False
        user.email_verified_at = timezone.now()
        user.save(update_fields=['email_verified_at'])
        row.delete()  # one-time use, even if same code is submitted again
        return True
