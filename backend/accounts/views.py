
from rest_framework import generics, status
from rest_framework.permissions import IsAuthenticated
from rest_framework.response import Response
from rest_framework.views import APIView

from rest_framework_simplejwt.exceptions import TokenError
from rest_framework_simplejwt.settings import api_settings
from rest_framework_simplejwt.tokens import RefreshToken

from .serializers import UserProfileSerializer
from rest_framework.permissions import AllowAny
from .email_verification import confirm_email_verification_token
from django.db import IntegrityError, transaction
from rest_framework.throttling import ScopedRateThrottle

from .serializers import UserRegistrationSerializer
from .email_verification import send_email_verification
from django.contrib.auth import get_user_model
from .serializers import ResendEmailVerificationSerializer
from django.core.exceptions import ValidationError as DjangoValidationError

from .password_reset import (
    send_password_reset_email,
    reset_password_with_token,
)

from .serializers import (
    PasswordResetRequestSerializer,
    PasswordResetConfirmSerializer,
)


from django.conf import settings

from .google_identity import (
    verify_google_identity,
    GoogleIdentityError,
    GoogleIdentityUnavailable,

)

from .social_accounts import (
    resolve_google_user,
    SocialAccountConflict,
    SocialAccountDisabled,
)

from .serializers import GoogleSignInSerializer

from .apple_challenges import (
    create_apple_sign_in_challenge,
    APPLE_CHALLENGE_TTL_SECONDS,
)


from .apple_identity import (
    AppleIdentityError,
    AppleIdentityUnavailable,
)

from .apple_challenges import (
    complete_apple_sign_in,
    AppleChallengeInvalid,
    AppleAccountUnverified,
)

from .social_accounts import (
    resolve_apple_user,
    SocialAccountEmailRequired,
)

from .serializers import AppleSignInSerializer



class UserProfileView(generics.RetrieveAPIView):
    serializer_class = UserProfileSerializer
    permission_classes = [IsAuthenticated]

    def get_object(self):
        return self.request.user


class LogoutView(APIView):
    permission_classes = [IsAuthenticated]

    def post(self, request):
        refresh_token = request.data.get("refresh")

        if not isinstance(refresh_token, str) or not refresh_token.strip():
            return Response(
                {"detail": "Refresh token is required."},
                status=status.HTTP_400_BAD_REQUEST,
            )

        try:
            token = RefreshToken(refresh_token)

            token_user_id = token.get(
                api_settings.USER_ID_CLAIM
            )

            current_user_id = getattr(
                request.user,
                api_settings.USER_ID_FIELD,
            )

            if str(token_user_id) != str(current_user_id):
                return Response(
                    {"detail": "Invalid refresh token."},
                    status=status.HTTP_400_BAD_REQUEST,
                )

            token.blacklist()

        except TokenError:
            return Response(
                {"detail": "Invalid refresh token."},
                status=status.HTTP_400_BAD_REQUEST,
            )

        return Response(
            status=status.HTTP_204_NO_CONTENT
        )


class EmailVerificationView(APIView):
    permission_classes = [AllowAny]
    authentication_classes = []

    throttle_classes = [ScopedRateThrottle]
    throttle_scope = "email_verification"
    def post(self, request):
        token = request.data.get("token")

        if (
            not isinstance(token, str)
            or not token.strip()
            or len(token) > 2048
        ):
            return Response(
                {"detail": "Invalid or expired token."},
                status=status.HTTP_400_BAD_REQUEST,
            )

        verified = confirm_email_verification_token(token)

        if not verified:
            return Response(
                {"detail": "Invalid or expired token."},
                status=status.HTTP_400_BAD_REQUEST,
            )

        return Response(
            {"detail": "Email verified successfully."},
            status=status.HTTP_200_OK,
        )


class RegisterView(APIView):
    permission_classes = [AllowAny]
    authentication_classes = []
    throttle_classes = [ScopedRateThrottle]
    throttle_scope = "registration"

    def post(self, request):
        serializer = UserRegistrationSerializer(
            data=request.data
        )
        serializer.is_valid(raise_exception=True)

        try:
            with transaction.atomic():
                user = serializer.save()

                transaction.on_commit(
                    lambda: send_email_verification(user)
                )

        except IntegrityError:
            return Response(
                {"email": ["Email is already registered."]},
                status=status.HTTP_400_BAD_REQUEST,
            )

        return Response(
            {
                "detail": (
                    "Account created. "
                    "Check your email to verify it."
                )
            },
            status=status.HTTP_201_CREATED,
        )


class ResendEmailVerificationView(APIView):
    permission_classes = [AllowAny]
    authentication_classes = []
    throttle_classes = [ScopedRateThrottle]
    throttle_scope = "verification_resend"

    def post(self, request):
        serializer = ResendEmailVerificationSerializer(
            data=request.data
        )
        serializer.is_valid(raise_exception=True)

        User = get_user_model()

        user = User.objects.filter(
            email__iexact=serializer.validated_data["email"],
            email_verified_at__isnull=True,
            is_active=True,
        ).first()

        if user is not None:
            transaction.on_commit(
                lambda user=user: send_email_verification(user)
            )

        return Response(
            {
                "detail": (
                    "If this email is registered and pending "
                    "verification, a verification email will be sent."
                )
            },
            status=status.HTTP_200_OK,
        )


class PasswordResetRequestView(APIView):
    permission_classes = [AllowAny]
    authentication_classes = []
    throttle_classes = [ScopedRateThrottle]
    throttle_scope = "password_reset_request"

    def post(self, request):
        serializer = PasswordResetRequestSerializer(
            data=request.data
        )
        serializer.is_valid(raise_exception=True)

        User = get_user_model()

        user = User.objects.filter(
            email__iexact=serializer.validated_data["email"],
            is_active=True,
            email_verified_at__isnull=False,
        ).first()

        if user is not None and user.has_usable_password():
            transaction.on_commit(
                lambda user=user: send_password_reset_email(user)
            )

        return Response(
            {
                "detail": (
                    "If this account is eligible, "
                    "password reset instructions will be sent."
                )
            },
            status=status.HTTP_200_OK,
        )


class PasswordResetConfirmView(APIView):
    permission_classes = [AllowAny]
    authentication_classes = []
    throttle_classes = [ScopedRateThrottle]
    throttle_scope = "password_reset_confirm"

    def post(self, request):
        serializer = PasswordResetConfirmSerializer(
            data=request.data
        )
        serializer.is_valid(raise_exception=True)

        data = serializer.validated_data

        try:
            success = reset_password_with_token(
                uidb64=data["uid"],
                token=data["token"],
                new_password=data["new_password"],
            )
        except DjangoValidationError as exc:
            return Response(
                {"new_password": exc.messages},
                status=status.HTTP_400_BAD_REQUEST,
            )

        if not success:
            return Response(
                {"detail": "Invalid or expired reset token."},
                status=status.HTTP_400_BAD_REQUEST,
            )

        return Response(
            {"detail": "Password has been reset successfully."},
            status=status.HTTP_200_OK,
        )



class GoogleSignInView(APIView):
    permission_classes = [AllowAny]
    authentication_classes = []
    throttle_classes = [ScopedRateThrottle]
    throttle_scope = "google_login"

    def post(self, request):
        serializer = GoogleSignInSerializer(
            data=request.data
        )
        serializer.is_valid(raise_exception=True)

        if not settings.GOOGLE_OAUTH_CLIENT_ID:
            return Response(
                {"detail": "Google sign-in is unavailable."},
                status=status.HTTP_503_SERVICE_UNAVAILABLE,
            )

        try:
            verified_identity = verify_google_identity(
                serializer.validated_data["id_token"]
            )

        except GoogleIdentityUnavailable:
            return Response(
                {
                    "detail": (
                        "Google sign-in is temporarily unavailable."
                    )
                },
                status=status.HTTP_503_SERVICE_UNAVAILABLE,
            )

        except GoogleIdentityError:
            return Response(
                {"detail": "Invalid Google identity token."},
                status=status.HTTP_401_UNAUTHORIZED,
            )

        try:
            user = resolve_google_user(verified_identity)

        except SocialAccountConflict:
            return Response(
                {
                    "detail": (
                        "This account cannot be linked "
                        "automatically."
                    )
                },
                status=status.HTTP_409_CONFLICT,
            )

        except SocialAccountDisabled:
            return Response(
                {"detail": "Account is unavailable."},
                status=status.HTTP_403_FORBIDDEN,
            )

        if not user.is_active:
            return Response(
                {"detail": "Account is unavailable."},
                status=status.HTTP_403_FORBIDDEN,
            )

        if user.email_verified_at is None:
            return Response(
                {
                    "code": "email_verification_required",
                    "detail": (
                        "Please verify your email address "
                        "before signing in."
                    ),
                },
                status=status.HTTP_403_FORBIDDEN,
            )

        refresh = RefreshToken.for_user(user)

        return Response(
            {
                "access": str(refresh.access_token),
                "refresh": str(refresh),
                "user": {
                    "id": user.pk,
                    "email": user.email,
                },
            },
            status=status.HTTP_200_OK,
        )



class AppleSignInChallengeView(APIView):
    permission_classes = [AllowAny]
    authentication_classes = []
    throttle_classes = [ScopedRateThrottle]
    throttle_scope = "apple_challenge"

    def post(self, request):
        if not settings.APPLE_CLIENT_IDS:
            return Response(
                {
                    "detail": (
                        "Apple sign-in is unavailable."
                    )
                },
                status=status.HTTP_503_SERVICE_UNAVAILABLE,
            )

        challenge, nonce_sha256 = (
            create_apple_sign_in_challenge()
        )

        return Response(
            {
                "challenge_id": str(challenge.id),
                "nonce_sha256": nonce_sha256,
                "expires_in": (
                    APPLE_CHALLENGE_TTL_SECONDS
                ),
            },
            status=status.HTTP_201_CREATED,
            headers={
                "Cache-Control": "no-store",
            },
        )



class AppleSignInView(APIView):
    permission_classes = [AllowAny]
    authentication_classes = []
    throttle_classes = [ScopedRateThrottle]
    throttle_scope = "apple_login"

    def post(self, request):
        serializer = AppleSignInSerializer(
            data=request.data
        )
        serializer.is_valid(raise_exception=True)

        if not settings.APPLE_CLIENT_IDS:
            return Response(
                {"detail": "Apple sign-in is unavailable."},
                status=status.HTTP_503_SERVICE_UNAVAILABLE,
            )

        data = serializer.validated_data

        try:
            user = complete_apple_sign_in(
                challenge_id=data["challenge_id"],
                id_token=data["id_token"],
            )

        except AppleChallengeInvalid:
            return Response(
                {"detail": "Invalid or expired challenge."},
                status=status.HTTP_400_BAD_REQUEST,
            )

        except AppleIdentityError:
            return Response(
                {"detail": "Invalid Apple identity token."},
                status=status.HTTP_401_UNAUTHORIZED,
            )

        except AppleIdentityUnavailable:
            return Response(
                {"detail": "Apple verification unavailable."},
                status=status.HTTP_503_SERVICE_UNAVAILABLE,
            )

        except SocialAccountEmailRequired:
            return Response(
                {
                    "code": "verified_email_required",
                    "detail": (
                        "A verified email is required "
                        "to create this account."
                    ),
                },
                status=status.HTTP_422_UNPROCESSABLE_ENTITY,
            )

        except SocialAccountConflict:
            return Response(
                {"detail": "Account cannot be linked automatically."},
                status=status.HTTP_409_CONFLICT,
            )

        except SocialAccountDisabled:
            return Response(
                {"detail": "Account is unavailable."},
                status=status.HTTP_403_FORBIDDEN,
            )

        except AppleAccountUnverified:
            return Response(
                {
                    "code": "email_verification_required",
                    "detail": "Please verify your email.",
                },
                status=status.HTTP_403_FORBIDDEN,
            )

        refresh = RefreshToken.for_user(user)

        return Response(
            {
                "access": str(refresh.access_token),
                "refresh": str(refresh),
                "user": {
                    "id": user.pk,
                    "email": user.email,
                },
            },
            status=status.HTTP_200_OK,
            headers={"Cache-Control": "no-store"},
        )
