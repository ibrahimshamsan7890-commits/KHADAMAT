import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

import '../../../core/config/social_auth_config.dart';
import 'auth_service.dart';

/// Native Google/Apple identity is verified by the existing Django endpoints.
/// Never trust email, displayName or client-provided provider IDs.
class SocialSignInService {
  SocialSignInService(this._auth);

  final AuthService _auth;
  bool _googleInitialized = false;

  Future<String> signInWithGoogle() async {
    if (kIsWeb || !(Platform.isAndroid || Platform.isIOS)) {
      throw const AuthFailure('الدخول عبر Google متاح على Android وiOS فقط.');
    }
    if (!SocialAuthConfig.googleConfigured) {
      throw const AuthFailure(
        'لم يتم إعداد تسجيل الدخول عبر Google لهذا الإصدار بعد.',
      );
    }
    try {
      final google = GoogleSignIn.instance;
      if (!_googleInitialized) {
        await google.initialize(
          clientId: Platform.isIOS ? SocialAuthConfig.googleIosClientId : null,
          serverClientId: SocialAuthConfig.googleWebClientId,
        );
        _googleInitialized = true;
      }
      if (!google.supportsAuthenticate()) {
        throw const AuthFailure(
          'تسجيل الدخول عبر Google غير مدعوم على هذا الجهاز.',
        );
      }
      final account = await google.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        throw const AuthFailure('لم تُصدر Google رمز هوية صالحًا.');
      }
      // Django verifies signature, issuer, audience and verified email.
      return await _auth.signInWithGoogleIdToken(idToken);
    } on GoogleSignInException catch (error) {
      if (error.code == GoogleSignInExceptionCode.canceled) {
        throw const AuthFailure('تم إلغاء تسجيل الدخول عبر Google.');
      }
      throw const AuthFailure(
        'تعذر تسجيل الدخول عبر Google. راجع إعدادات OAuth.',
      );
    }
  }

  Future<String> signInWithApple() async {
    if (kIsWeb || !(Platform.isAndroid || Platform.isIOS)) {
      throw const AuthFailure('الدخول عبر Apple متاح على Android وiOS فقط.');
    }
    if (Platform.isAndroid && !SocialAuthConfig.appleAndroidConfigured) {
      throw const AuthFailure(
        'يتطلب Apple على Android نطاق HTTPS وService ID مهيأين.',
      );
    }
    try {
      // One-time server-stored challenge prevents replay. The nonce sent to
      // Apple must match the value the Django Apple verifier expects.
      final challenge = await _auth.requestAppleChallenge();
      final credential = await SignInWithApple.getAppleIDCredential(
        scopes: const [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
        nonce: challenge.nonceSha256,
        state: challenge.id,
        webAuthenticationOptions: Platform.isAndroid
            ? WebAuthenticationOptions(
                clientId: SocialAuthConfig.appleServiceId,
                redirectUri: Uri.parse(SocialAuthConfig.appleRedirectUri),
              )
            : null,
      );
      if (credential.state != null && credential.state != challenge.id) {
        throw const AuthFailure('فشل التحقق من مطابقة طلب Apple.');
      }
      final idToken = credential.identityToken;
      if (idToken == null || idToken.isEmpty) {
        throw const AuthFailure('لم تصدر Apple رمز هوية صالحًا.');
      }
      return await _auth.signInWithAppleIdToken(
        challengeId: challenge.id,
        idToken: idToken,
      );
    } on SignInWithAppleAuthorizationException catch (error) {
      if (error.code == AuthorizationErrorCode.canceled) {
        throw const AuthFailure('تم إلغاء تسجيل الدخول عبر Apple.');
      }
      throw const AuthFailure('تعذر إتمام تسجيل الدخول عبر Apple.');
    }
  }
}
