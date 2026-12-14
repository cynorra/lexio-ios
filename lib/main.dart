import 'dart:ui';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'account.dart';
import 'ads.dart';
import 'app.dart';
import 'data.dart';
import 'model.dart';
import 'shots.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await initializeDateFormatting();
  final prefs = await SharedPreferences.getInstance();
  final model = AppModel(prefs, Repository(), Account(),
      deviceLanguage: PlatformDispatcher.instance.locale.languageCode);
  if (screenshotMode) {
    final turkish = shotLanguage == 'tr';
    await model.setLanguage(turkish ? 'tr' : 'en');
    await model.setCountry(turkish ? 'TR' : 'US');
    await model.continueAsGuest();
  }
  runApp(LexioApp(model));
  if (screenshotMode) return;
  WidgetsBinding.instance.addPostFrameCallback((_) async {
    if (model.account.member != null) {
      model.sync();
    } else if (model.guest) {
      model.ensureSession();
    }
    await Ads.initialize();
    await _maybeAskForReview(prefs);
  });
}

/// Once, from the second launch on.
Future<void> _maybeAskForReview(SharedPreferences prefs) async {
  final launches = (prefs.getInt('launches') ?? 0) + 1;
  await prefs.setInt('launches', launches);
  if (launches < 2 || (prefs.getBool('review_asked') ?? false)) return;
  try {
    final review = InAppReview.instance;
    if (await review.isAvailable()) {
      await prefs.setBool('review_asked', true);
      await review.requestReview();
    }
  } catch (e) {
    debugPrint('Review unavailable: $e');
  }
}
