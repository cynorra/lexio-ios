import 'dart:io' show Platform;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

/// Apple, Google and guest sign-in on Firebase.
class Account {
  Account({FirebaseAuth? auth}) : _auth = auth ?? FirebaseAuth.instance;
  final FirebaseAuth _auth;
  bool _googleReady = false;

  User? get user => _auth.currentUser;

  /// The signed-in user, not counting guests.
  User? get member => user == null || user!.isAnonymous ? null : user;

  AppleAuthProvider get _apple => AppleAuthProvider()
    ..addScope('email')
    ..addScope('name');

  Future<void> signInAsGuest() async {
    if (_auth.currentUser == null) await _auth.signInAnonymously();
  }

  Future<void> signInWithApple() => _auth.signInWithProvider(_apple);

  Future<AuthCredential> _googleCredential() async {
    if (!_googleReady) {
      await GoogleSignIn.instance.initialize();
      _googleReady = true;
    }
    final account = await GoogleSignIn.instance.authenticate();
    return GoogleAuthProvider.credential(idToken: account.authentication.idToken);
  }

  Future<void> signInWithGoogle() async => _auth.signInWithCredential(await _googleCredential());

  Future<void> signOut() async {
    await _auth.signOut();
    if (_googleReady) await GoogleSignIn.instance.signOut();
  }

  /// Confirms identity (required by Firebase and, for Apple, to revoke the
  /// token), runs [removeData] while still signed in, then deletes the account.
  Future<void> delete(Future<void> Function(String uid) removeData) async {
    final current = member;
    if (current == null) return;
    final providers = current.providerData.map((p) => p.providerId);
    if (providers.contains('apple.com')) {
      final again = await current.reauthenticateWithProvider(_apple);
      final code = again.additionalUserInfo?.authorizationCode;
      if (Platform.isIOS && code != null) {
        // Revoking needs the Apple key set up in Firebase. Deleting the
        // account must still go through when it is missing or Apple is down.
        try {
          await _auth.revokeTokenWithAuthorizationCode(code);
        } catch (e) {
          debugPrint('Apple token not revoked: $e');
        }
      }
    } else if (providers.contains('google.com')) {
      await current.reauthenticateWithCredential(await _googleCredential());
    }
    await removeData(current.uid);
    await current.delete();
  }
}
