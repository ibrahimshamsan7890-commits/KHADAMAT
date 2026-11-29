
from rest_framework.exceptions import AuthenticationFailed
from rest_framework_simplejwt.authentication import JWTAuthentication


def verified_user_authentication_rule(user):
    return (
        user is not None
        and user.is_active
        and user.email_verified_at is not None
    )


class VerifiedEmailJWTAuthentication(JWTAuthentication):

    def get_user(self, validated_token):
        user = super().get_user(validated_token)

        if not verified_user_authentication_rule(user):
            raise AuthenticationFailed(
                "Authentication credentials were not accepted.",
                code="email_unverified",
            )

        return user
