import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:google_sign_in/google_sign_in.dart';

/// Google sign-in for google_sign_in 7, which is a single shared object that
/// must be initialised once before use.
///
/// On the web, Firebase's own Google pop-up is used (google_sign_in 7 on the
/// web works through a rendered button instead of a function call). On
/// Android and iOS the Google account picker is used and its ID token is
/// handed to Firebase.
class GoogleAuth {
  GoogleAuth._();

  static Future<void>? _initialised;

  static Future<void> _ensureInitialised() =>
      _initialised ??= GoogleSignIn.instance.initialize();

  /// Signs in and returns the Firebase user, or null if the farmer closed the
  /// account picker without choosing.
  static Future<UserCredential?> signIn() async {
    if (kIsWeb) {
      return FirebaseAuth.instance.signInWithPopup(GoogleAuthProvider());
    }
    await _ensureInitialised();
    try {
      final account = await GoogleSignIn.instance.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null) {
        throw FirebaseAuthException(
          code: 'missing-google-id-token',
          message: 'Google did not return an ID token.',
        );
      }
      return FirebaseAuth.instance.signInWithCredential(
        GoogleAuthProvider.credential(idToken: idToken),
      );
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return null;
      rethrow;
    }
  }

  /// Forgets the chosen Google account on this device. Never throws.
  static Future<void> signOut() async {
    if (kIsWeb) return;
    try {
      await _ensureInitialised();
      await GoogleSignIn.instance.signOut();
    } catch (_) {}
  }
}
