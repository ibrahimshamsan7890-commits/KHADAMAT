
from django.conf import settings
from django.core.exceptions import ValidationError
from django.core.validators import validate_email

from google.auth.transport import requests as google_requests
from google.oauth2 import id_token
from google.auth.exceptions import GoogleAuthError, TransportError

class GoogleIdentityError(Exception):
    pass

class GoogleIdentityUnavailable(Exception):
    pass



def verify_google_identity(token):
    client_id = settings.GOOGLE_OAUTH_CLIENT_ID

    if not client_id:
        raise GoogleIdentityError(
            "Google sign-in is not configured."
        )

    if (
        not isinstance(token, str)
        or not 20 <= len(token) <= 8192
    ):
        raise GoogleIdentityError(
            "Invalid Google identity token."
        )

    
    google_request = google_requests.Request()

    def request_with_timeout(url, **kwargs):
        kwargs["timeout"] = 5
        return google_request(url, **kwargs)

    try:
        claims = id_token.verify_oauth2_token(
            token,
            request_with_timeout,
            audience=client_id,
        )

    except TransportError as exc:
        raise GoogleIdentityUnavailable(
            "Google verification service unavailable."
        ) from exc

    except (ValueError, GoogleAuthError) as exc:
        raise GoogleIdentityError(
            "Invalid Google identity token."
        ) from exc


    if not isinstance(claims, dict):
        raise GoogleIdentityError(
            "Invalid Google identity."
        )

    if claims.get("iss") not in (
        "accounts.google.com",
        "https://accounts.google.com",
    ):
        raise GoogleIdentityError(
            "Invalid Google issuer."
        )

    if claims.get("aud") != client_id:
        raise GoogleIdentityError(
            "Invalid Google audience."
        )

    subject = claims.get("sub")
    email = claims.get("email")

    if (
        not isinstance(subject, str)
        or not 1 <= len(subject) <= 255
    ):
        raise GoogleIdentityError(
            "Invalid Google subject."
        )

    if claims.get("email_verified") is not True:
        raise GoogleIdentityError(
            "Google email is not verified."
        )

    if not isinstance(email, str):
        raise GoogleIdentityError(
            "Invalid Google email."
        )

    email = email.strip().lower()

    try:
        validate_email(email)
    except ValidationError as exc:
        raise GoogleIdentityError(
            "Invalid Google email."
        ) from exc

    return {
        "subject": subject,
        "email": email,
    }
