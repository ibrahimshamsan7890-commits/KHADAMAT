"""Persistent verification state for the 6-digit email code flow."""
from django.conf import settings
from django.db import models


class EmailVerificationOTP(models.Model):
    user = models.OneToOneField(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name='email_verification_otp',
    )
    digest = models.CharField(max_length=64)
    salt = models.CharField(max_length=32)
    expires_at = models.DateTimeField()
    attempts = models.PositiveSmallIntegerField(default=0)
    sent_at = models.DateTimeField()
    window_started_at = models.DateTimeField()
    sent_in_window = models.PositiveSmallIntegerField(default=0)

    class Meta:
        verbose_name = 'Email verification code'
        verbose_name_plural = 'Email verification codes'
