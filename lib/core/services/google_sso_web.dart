import 'dart:async';
import 'dart:js_interop';

@JS('magiqueGoogleSignIn')
external JSPromise<JSString>? _magiqueGoogleSignIn(JSString clientId);

/// Triggers Google Identity Services on Web and returns the cryptographically signed ID Token JWT.
Future<String?> platformTriggerGoogleSignIn(String clientId) async {
  try {
    final promise = _magiqueGoogleSignIn(clientId.toJS);
    if (promise == null) return null;
    final jsResult = await promise.toDart;
    return jsResult.toDart;
  } catch (e) {
    return null;
  }
}
