
from django.contrib.auth import get_user_model
from django.core import signing
from django.db import transaction
from django.utils import timezone
from django.conf import settings
from django.core.mail import send_mail


TOKEN_SALT = "khadamat.email-verification.v1"
TOKEN_MAX_AGE_SECONDS = 24 * 60 * 60


def create_email_verification_token(user):
    if user.pk is None:
        raise ValueError("User must be saved first.")

    return signing.dumps(
        {
            "user_id": user.pk,
            "email": user.email,
        },
        salt=TOKEN_SALT,
    )


def confirm_email_verification_token(token):
    try:
        data = signing.loads(
            token,
            salt=TOKEN_SALT,
            max_age=TOKEN_MAX_AGE_SECONDS,
        )
    except (signing.BadSignature, ValueError, TypeError):
        return False

    if not isinstance(data, dict):
        return False

    user_id = data.get("user_id")
    email = data.get("email")

    if not isinstance(user_id, int) or not isinstance(email, str):
        return False

    User = get_user_model()

    with transaction.atomic():
        user = (
            User.objects
            .select_for_update()
            .filter(pk=user_id, email=email)
            .first()
        )

        if user is None or user.email_verified_at is not None:
            return False

        user.email_verified_at = timezone.now()
        user.save(update_fields=["email_verified_at"])

    return True


def send_email_verification(user):
    token = create_email_verification_token(user)

    return send_mail(
        subject="KHADAMAT - Verify your email",
        message=(
            "Welcome to KHADAMAT.\n\n"
            f"Verification token: {token}\n\n"
            "This token expires in 24 hours.\n"
            "If you did not create this account, "
            "you can ignore this message."
        ),
        from_email=settings.DEFAULT_FROM_EMAIL,
        recipient_list=[user.email],
        fail_silently=False,
    )
