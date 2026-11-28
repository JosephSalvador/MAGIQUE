import 'google_sso_stub.dart'
    if (dart.library.js_interop) 'google_sso_web.dart';

/// Enterprise Google Single Sign-On (OIDC / OAuth 2.0) Service.
class GoogleSsoService {
  const GoogleSsoService._();

  /// Prompts Google Identity Services (GIS) on web and returns the cryptographically
  /// signed Google ID Token (JWT). Returns `null` if user dismisses or on non-web fallback.
  static Future<String?> requestGoogleIdToken(String clientId) async {
    return await platformTriggerGoogleSignIn(clientId);
  }
}
