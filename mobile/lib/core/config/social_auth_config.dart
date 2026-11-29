/// Public OAuth identifiers. Never place OAuth client secrets or private keys
/// in a Flutter app, a dart-define file committed to Git, or the APK/IPA.
class SocialAuthConfig {
  const SocialAuthConfig._();

  static const googleWebClientId = String.fromEnvironment(
    'GOOGLE_WEB_CLIENT_ID',
  );
  static const googleIosClientId = String.fromEnvironment(
    'GOOGLE_IOS_CLIENT_ID',
  );
  static const appleServiceId = String.fromEnvironment('APPLE_SERVICE_ID');
  static const appleRedirectUri = String.fromEnvironment('APPLE_REDIRECT_URI');

  static bool get googleConfigured => googleWebClientId.isNotEmpty;
  static bool get appleAndroidConfigured =>
      appleServiceId.isNotEmpty &&
      Uri.tryParse(appleRedirectUri)?.scheme == 'https';
}
