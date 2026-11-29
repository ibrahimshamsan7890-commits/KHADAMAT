
from django.contrib.auth import get_user_model
from django.db import IntegrityError, transaction
from django.utils import timezone

from .models import SocialIdentity
from .email_verification import send_email_verification

class SocialAccountConflict(Exception):
    pass


class SocialAccountDisabled(Exception):
    pass

class SocialAccountEmailRequired(Exception):
    pass


def resolve_google_user(verified_identity):
    """
    Accept only identity data returned by
    verify_google_identity(), never raw client input.
    """
    subject = verified_identity["subject"]
    email = verified_identity["email"]

    User = get_user_model()

    try:
        with transaction.atomic():
            identity = (
                SocialIdentity.objects
                .select_related("user")
                .filter(
                    provider=SocialIdentity.Provider.GOOGLE,
                    subject=subject,
                )
                .first()
            )

            if identity is not None:
                if not identity.user.is_active:
                    raise SocialAccountDisabled(
                        "Account is disabled."
                    )
                return identity.user
            
            # Never automatically link by matching email.
            if User.objects.filter(
                email__iexact=email
            ).exists():
                raise SocialAccountConflict(
                    "An account with this email already exists."
                )

            user = User.objects.create_user(
                email=email,
                password=None,
            )

            # Google is authoritative for @gmail.com.
            # Other domains require separate email confirmation.
           
            if email.rpartition("@")[2] == "gmail.com":
                user.email_verified_at = timezone.now()
                user.save(
                    update_fields=["email_verified_at"]
                )
            else:
                transaction.on_commit(
                    lambda user=user: send_email_verification(user)
                )


            SocialIdentity.objects.create(
                user=user,
                provider=SocialIdentity.Provider.GOOGLE,
                subject=subject,
            )

            return user

    except IntegrityError as exc:
        raise SocialAccountConflict(
            "Google account could not be linked."
        ) from exc


def resolve_apple_user(verified_identity):
    """
    Accept only verified Apple identity claims.
    Never automatically link accounts by email.
    """
    subject = verified_identity["subject"]
    email = verified_identity.get("email")

    User = get_user_model()

    try:
        with transaction.atomic():
            identity = (
                SocialIdentity.objects
                .select_related("user")
                .filter(
                    provider=SocialIdentity.Provider.APPLE,
                    subject=subject,
                )
                .first()
            )

            if identity is not None:
                if not identity.user.is_active:
                    raise SocialAccountDisabled(
                        "Account is disabled."
                    )

                return identity.user

            if not email:
                raise SocialAccountEmailRequired(
                    "A verified email is required "
                    "for initial registration."
                )

            if User.objects.filter(
                email__iexact=email
            ).exists():
                raise SocialAccountConflict(
                    "An account with this email already exists."
                )

            user = User.objects.create_user(
                email=email,
                password=None,
            )

            user.email_verified_at = timezone.now()
            user.save(
                update_fields=["email_verified_at"]
            )

            SocialIdentity.objects.create(
                user=user,
                provider=SocialIdentity.Provider.APPLE,
                subject=subject,
            )

            return user

    except IntegrityError as exc:
        raise SocialAccountConflict(
            "Apple account could not be linked."
        ) from exc
