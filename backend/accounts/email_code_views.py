"""Parallel OTP endpoints; existing signed-token APIs remain unchanged."""
from smtplib import SMTPException

from django.contrib.auth import get_user_model
from django.db import IntegrityError, transaction
from rest_framework import serializers, status
from rest_framework.permissions import AllowAny
from rest_framework.response import Response
from rest_framework.throttling import ScopedRateThrottle
from rest_framework.views import APIView

from .email_code import confirm_email_code, send_email_code
from .serializers import UserRegistrationSerializer, ResendEmailVerificationSerializer


class _PublicView(APIView):
    permission_classes = [AllowAny]
    authentication_classes = []
    throttle_classes = [ScopedRateThrottle]


class RegisterWithCodeView(_PublicView):
    throttle_scope = 'registration'

    def post(self, request):
        serializer = UserRegistrationSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        try:
            with transaction.atomic():
                user = serializer.save()
        except IntegrityError:
            return Response({'email': ['Email is already registered.']}, status=400)

        sent = True
        try:
            sent = send_email_code(user)
        except (SMTPException, OSError, TimeoutError):
            sent = False
        # The account was created even if SMTP delivery failed. The user can resend.
        return Response({
            'detail': 'Account created. Confirm the 6-digit code sent to your email.',
            'email_sent': sent,
        }, status=status.HTTP_201_CREATED)


class VerifyEmailCodeView(_PublicView):
    throttle_scope = 'email_verification'

    class InputSerializer(serializers.Serializer):
        email = serializers.EmailField(max_length=254)
        code = serializers.RegexField(regex=r'^\d{6}$', max_length=6)

    def post(self, request):
        serializer = self.InputSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        data = serializer.validated_data
        if not confirm_email_code(data['email'], data['code']):
            return Response(
                {'detail': 'Invalid, expired or exhausted confirmation code.'},
                status=status.HTTP_400_BAD_REQUEST,
            )
        return Response({'detail': 'Email verified successfully.'}, status=200)


class ResendEmailCodeView(_PublicView):
    throttle_scope = 'verification_resend'

    def post(self, request):
        serializer = ResendEmailVerificationSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        user = get_user_model().objects.filter(
            email__iexact=serializer.validated_data['email'],
            is_active=True,
            email_verified_at__isnull=True,
        ).first()
        if user is not None:
            try:
                send_email_code(user)
            except (SMTPException, OSError, TimeoutError):
                # Do not reveal whether the account exists or the email provider failed.
                pass
        return Response({
            'detail': 'If verification is pending, a code will be sent if allowed.'
        }, status=200)
