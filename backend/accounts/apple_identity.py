
import hashlib
import hmac

import jwt

from django.conf import settings
from django.core.exceptions import ValidationError
from django.core.validators import validate_email

from jwt.exceptions import (
    PyJWTError,
    PyJWKClientConnectionError,
)


APPLE_ISSUER = "https://appleid.apple.com"
APPLE_JWKS_URL = "https://appleid.apple.com/auth/keys"


class AppleIdentityError(Exception):
    pass


class AppleIdentityUnavailable(Exception):
    pass


_apple_jwks_client = jwt.PyJWKClient(
    APPLE_JWKS_URL,
    cache_jwk_set=True,
    lifespan=300,
    timeout=5,
)


def verify_apple_identity(token, expected_nonce):
    """
    Verify an Apple identity token.

    expected_nonce must originate from a trusted,
    server-generated authentication challenge.
    Never trust a nonce supplied without a
    server-side challenge check.
    """

    allowed_audiences = settings.APPLE_CLIENT_IDS

    if not allowed_audiences:
        raise AppleIdentityUnavailable(
            "Apple sign-in is not configured."
        )

    if (
        not isinstance(token, str)
        or not 20 <= len(token) <= 8192
    ):
        raise AppleIdentityError(
            "Invalid Apple identity token."
        )

    if (
        not isinstance(expected_nonce, str)
        or not 16 <= len(expected_nonce) <= 256
    ):
        raise AppleIdentityError(
            "Invalid authentication nonce."
        )

    try:
        signing_key = (
            _apple_jwks_client.get_signing_key_from_jwt(
                token
            )
        )

        claims = jwt.decode(
            token,
            signing_key.key,
            algorithms=["RS256"],
            audience=allowed_audiences,
            issuer=APPLE_ISSUER,
            options={
                "require": [
                    "exp",
                    "iat",
                    "iss",
                    "aud",
                    "sub",
                    "nonce",
                ],
            },
            leeway=30,
        )

    except PyJWKClientConnectionError as exc:
        raise AppleIdentityUnavailable(
            "Apple verification service unavailable."
        ) from exc

    except (PyJWTError, ValueError, TypeError) as exc:
        raise AppleIdentityError(
            "Invalid Apple identity token."
        ) from exc

    expected_nonce_hash = hashlib.sha256(
        expected_nonce.encode("utf-8")
    ).hexdigest()

    token_nonce = claims.get("nonce")

    if (
        not isinstance(token_nonce, str)
        or not hmac.compare_digest(
            token_nonce,
            expected_nonce_hash,
        )
    ):
        raise AppleIdentityError(
            "Invalid authentication nonce."
        )

    subject = claims.get("sub")

    if (
        not isinstance(subject, str)
        or not 1 <= len(subject) <= 255
    ):
        raise AppleIdentityError(
            "Invalid Apple subject."
        )

    email = claims.get("email")

    if email is not None:
        if (
            not isinstance(email, str)
            or len(email) > 254
        ):
            raise AppleIdentityError(
                "Invalid Apple email."
            )

        verified = claims.get("email_verified")

        if not (
            verified is True
            or verified == "true"
        ):
            raise AppleIdentityError(
                "Apple email is not verified."
            )

        email = email.strip().lower()

        try:
            validate_email(email)
        except ValidationError as exc:
            raise AppleIdentityError(
                "Invalid Apple email."
            ) from exc

    return {
        "subject": subject,
        "email": email,
    }
