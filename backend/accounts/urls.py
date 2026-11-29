
from django.urls import path

from .token_views import (
    ThrottledTokenObtainPairView,
    ThrottledTokenRefreshView,
)

from .views import (
    UserProfileView,
    LogoutView,
    EmailVerificationView,
    RegisterView,
    ResendEmailVerificationView,
    PasswordResetRequestView,
    PasswordResetConfirmView,
    GoogleSignInView
)
from .views import AppleSignInChallengeView
from .views import AppleSignInView


urlpatterns = [
    # Current user profile
    path(
        "me/",
        UserProfileView.as_view(),
        name="accounts-me",
    ),

    # Login with email and password
    path(
        "token/",
        ThrottledTokenObtainPairView.as_view(),
        name="accounts-token",
    ),

    # Refresh JWT tokens
    path(
        "token/refresh/",
        ThrottledTokenRefreshView.as_view(),
        name="accounts-token-refresh",
    ),

    # Logout
    path(
        "logout/",
        LogoutView.as_view(),
        name="accounts-logout",
    ),

    # Verify email address
    path(
        "verify-email/",
        EmailVerificationView.as_view(),
        name="accounts-verify-email",
    ),

    # Register a new customer
    path(
        "register/",
        RegisterView.as_view(),
        name="accounts-register",
    ),
    path(
    "resend-verification/",
    ResendEmailVerificationView.as_view(),
    name="accounts-resend-verification",
),
path(
    "password-reset/request/",
    PasswordResetRequestView.as_view(),
    name="accounts-password-reset-request",
),

path(
    "password-reset/confirm/",
    PasswordResetConfirmView.as_view(),
    name="accounts-password-reset-confirm",
),
path(
    "google/",
    GoogleSignInView.as_view(),
    name="accounts-google",
),
path(
    "apple/challenge/",
    AppleSignInChallengeView.as_view(),
    name="accounts-apple-challenge",
),
path(
    "apple/",
    AppleSignInView.as_view(),
    name="accounts-apple",
),
]

# New 6-digit email confirmation flow. Legacy routes remain for compatibility.
from .email_code_views import (
    RegisterWithCodeView,
    VerifyEmailCodeView,
    ResendEmailCodeView,
)
urlpatterns += [
    path('register-code/', RegisterWithCodeView.as_view(), name='accounts-register-code'),
    path('verify-email-code/', VerifyEmailCodeView.as_view(), name='accounts-verify-email-code'),
    path('resend-verification-code/', ResendEmailCodeView.as_view(), name='accounts-resend-code'),
]
