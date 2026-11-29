
import hashlib
import secrets

from datetime import timedelta

from django.utils import timezone

from .models import AppleSignInChallenge

from django.db import transaction

from .apple_identity import verify_apple_identity
from .social_accounts import resolve_apple_user


APPLE_CHALLENGE_TTL_SECONDS = 300


def create_apple_sign_in_challenge():
    raw_nonce = secrets.token_urlsafe(32)

    challenge = AppleSignInChallenge.objects.create(
        raw_nonce=raw_nonce,
        expires_at=(
            timezone.now()
            + timedelta(
                seconds=APPLE_CHALLENGE_TTL_SECONDS
            )
        ),
    )

    nonce_sha256 = hashlib.sha256(
        raw_nonce.encode("utf-8")
    ).hexdigest()

    return challenge, nonce_sha256


class AppleChallengeInvalid(Exception):
    pass


class AppleAccountUnverified(Exception):
    pass


def complete_apple_sign_in(challenge_id, id_token):
    # Read the challenge before signature verification.
    challenge = AppleSignInChallenge.objects.filter(
        pk=challenge_id
    ).first()

    if challenge is None or not challenge.is_usable():
        raise AppleChallengeInvalid(
            "Invalid or expired challenge."
        )

    # Verify Apple's identity token outside the DB lock.
    verified_identity = verify_apple_identity(
        id_token,
        challenge.raw_nonce,
    )

    with transaction.atomic():
        # Lock the row and check again against replay.
        locked_challenge = (
            AppleSignInChallenge.objects
            .select_for_update()
            .filter(pk=challenge_id)
            .first()
        )

        if (
            locked_challenge is None
            or not locked_challenge.is_usable()
            or locked_challenge.raw_nonce
            != challenge.raw_nonce
        ):
            raise AppleChallengeInvalid(
                "Invalid or expired challenge."
            )

        user = resolve_apple_user(
            verified_identity
        )

        if user.email_verified_at is None:
            raise AppleAccountUnverified(
                "Email verification is required."
            )

        locked_challenge.consumed_at = timezone.now()
        locked_challenge.save(
            update_fields=["consumed_at"]
        )

        return user
