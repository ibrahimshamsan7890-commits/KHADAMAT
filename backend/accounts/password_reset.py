
from django.conf import settings
from django.contrib.auth import get_user_model
from django.contrib.auth.password_validation import validate_password
from django.contrib.auth.tokens import default_token_generator
from django.core.exceptions import ValidationError
from django.core.mail import send_mail
from django.db import transaction
from django.utils.encoding import force_bytes, force_str
from django.utils.http import (
    urlsafe_base64_encode,
    urlsafe_base64_decode,
)
from django.utils import timezone

from rest_framework_simplejwt.token_blacklist.models import (
    OutstandingToken,
    BlacklistedToken,
)

def send_password_reset_email(user):
    uid = urlsafe_base64_encode(force_bytes(user.pk))
    token = default_token_generator.make_token(user)

    return send_mail(
        subject="KHADAMAT - Password Reset",
        message=(
            "A password reset was requested for your account.\n\n"
            f"Reset UID: {uid}\n"
            f"Reset token: {token}\n\n"
            "These details expire in 30 minutes.\n"
            "If you did not request this, ignore this email."
        ),
        from_email=settings.DEFAULT_FROM_EMAIL,
        recipient_list=[user.email],
        fail_silently=False,
    )


def reset_password_with_token(uidb64, token, new_password):
    User = get_user_model()

    try:
        pk = User._meta.pk.to_python(
            force_str(urlsafe_base64_decode(uidb64))
        )
    except (
        ValueError,
        TypeError,
        OverflowError,
        UnicodeDecodeError,
        ValidationError,
    ):
        return False

    with transaction.atomic():
        user = (
            User.objects.select_for_update()
            .filter(
                pk=pk,
                is_active=True,
                email_verified_at__isnull=False,
            )
            .first()
        )

        if user is None or not user.has_usable_password():
            return False

        if not default_token_generator.check_token(user, token):
            return False

        validate_password(new_password, user=user)

        user.set_password(new_password)
        user.save(update_fields=["password"])
        
        # Revoke all active refresh tokens for this user
        active_tokens = OutstandingToken.objects.filter(
            user=user,
            expires_at__gt=timezone.now(),
        )

        for outstanding_token in active_tokens.iterator():
            BlacklistedToken.objects.get_or_create(
                token=outstanding_token
            )

    return True

