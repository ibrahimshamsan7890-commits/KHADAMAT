
from django.db import models
from django.contrib.auth.models import AbstractUser
from django.utils import timezone
from .managers import UserManager
from django.conf import settings
import uuid


class User(AbstractUser):
    username = None

    email = models.EmailField(
        unique=True,
        max_length=254,
    )
    email_verified_at = models.DateTimeField(
    null=True,
    blank=True,
)

    USERNAME_FIELD = "email"
    REQUIRED_FIELDS = []

    objects = UserManager()


class SocialIdentity(models.Model):

    class Provider(models.TextChoices):
        GOOGLE = "google", "Google"
        APPLE = "apple", "Apple"

    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name="social_identities",
    )

    provider = models.CharField(
        max_length=10,
        choices=Provider.choices,
    )

    subject = models.CharField(
        max_length=255,
    )

    created_at = models.DateTimeField(
        auto_now_add=True,
    )

    class Meta:
        constraints = [
            models.UniqueConstraint(
                fields=["provider", "subject"],
                name="unique_social_provider_subject",
            ),
            models.UniqueConstraint(
                fields=["user", "provider"],
                name="unique_social_user_provider",
            ),
        ]


class AppleSignInChallenge(models.Model):
    id = models.UUIDField(
        primary_key=True,
        default=uuid.uuid4,
        editable=False,
    )

    raw_nonce = models.CharField(
        max_length=128,
        unique=True,
        editable=False,
    )

    created_at = models.DateTimeField(
        auto_now_add=True,
    )

    expires_at = models.DateTimeField(
        db_index=True,
    )

    consumed_at = models.DateTimeField(
        null=True,
        blank=True,
    )

    def is_usable(self):
        return (
            self.consumed_at is None
            and self.expires_at > timezone.now()
        )

# Include the persistent six-digit email code model for migrations.
from .email_code_model import EmailVerificationOTP

