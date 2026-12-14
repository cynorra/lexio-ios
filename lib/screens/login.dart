import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:url_launcher/url_launcher.dart';
import '../app.dart';
import '../links.dart';
import '../model.dart';
import '../strings.dart';
import '../theme.dart';

bool _cancelled(Object e) =>
    e is GoogleSignInException && e.code == GoogleSignInExceptionCode.canceled ||
    e is FirebaseAuthException && (e.code == 'canceled' || e.code == 'web-context-canceled');

class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final m = Scope.of(context);
    return Scaffold(
      backgroundColor: heroEdge,
      body: DecoratedBox(
        decoration: const BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [heroTop, heroEdge])),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(28),
              child: Column(children: [
                ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: Image.asset('assets/icon/app_icon_512.png', width: 104, height: 104)),
                const SizedBox(height: 18),
                Text('Lexio', style: serif(44, color: Colors.white)),
                const SizedBox(height: 6),
                Text(t('login_tagline'),
                    textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFFDBA74))),
                const SizedBox(height: 40),
                SignInButtons(model: m),
                const SizedBox(height: 14),
                TextButton(
                    onPressed: () => _guard(context, m.continueAsGuest),
                    child: Text(t('btn_guest'), style: const TextStyle(color: Colors.white))),
                const SizedBox(height: 26),
                Text(t('legal_disclaimer'),
                    textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF9DB0D0), fontSize: 12)),
                TextButton(
                    onPressed: () => launchUrl(Uri.parse(privacyUrl)),
                    child: Text(t('btn_privacy_policy'), style: const TextStyle(fontSize: 12))),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> _guard(BuildContext context, Future<void> Function() action) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await action();
  } catch (e) {
    debugPrint('Sign-in failed: $e');
    if (!_cancelled(e)) messenger.showSnackBar(SnackBar(content: Text(t('sign_in_failed'))));
  }
}

/// Apple first, then Google. Also used from the guest profile.
class SignInButtons extends StatelessWidget {
  const SignInButtons({super.key, required this.model});
  final AppModel model;

  @override
  Widget build(BuildContext context) {
    ButtonStyle white() => FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: Colors.black);
    return Column(children: [
      FilledButton.icon(
          style: white(),
          onPressed: () => _guard(context, () => model.signIn(apple: true)),
          icon: const Icon(Icons.apple),
          label: Text(t('btn_apple_signin'))),
      const SizedBox(height: 10),
      FilledButton.icon(
          style: white(),
          onPressed: () => _guard(context, () => model.signIn(apple: false)),
          icon: const Text('G', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
          label: Text(t('btn_google_signin'))),
    ]);
  }
}
