import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'account.dart';
import 'data.dart';
import 'logic.dart';
import 'models.dart';
import 'strings.dart';

/// Settings, session and progress for the whole app.
class AppModel extends ChangeNotifier {
  AppModel(this.prefs, this.repo, this.account, {String deviceLanguage = 'en'}) {
    final saved = prefs.getString('language') ?? deviceLanguage;
    appLanguage = supportedLanguages.contains(saved) ? saved : 'en';
    progress = _local(_key).expire(DateTime.now());
  }

  final SharedPreferences prefs;
  final Repository repo;
  final Account account;
  late Progress progress;

  /// False until the server copy has been merged, so it is never overwritten with less.
  bool _synced = false;

  bool get guest => prefs.getBool('guest') ?? false;
  bool get entered => account.member != null || guest;
  bool get darkTheme => prefs.getBool('dark') ?? true;
  String get language => appLanguage;
  String get country {
    final c = prefs.getString('country');
    return jurisdictions.contains(c) ? c! : 'US';
  }

  String get exam {
    final e = prefs.getString('exam');
    return e != null && findExam(e) != null ? e : defaultExam(country);
  }

  String get displayName {
    final user = account.member;
    if (user == null) return t('guest_name');
    final name = user.displayName?.trim() ?? '';
    return name.isNotEmpty ? name : t('leaderboard_default_name');
  }

  String get _key => 'progress_${account.member?.uid ?? 'guest'}';

  Progress _local(String key) {
    final raw = prefs.getString(key);
    if (raw == null) return const Progress();
    try {
      return Progress.fromMap(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const Progress();
    }
  }

  Future<void> setLanguage(String code) async {
    appLanguage = code;
    await prefs.setString('language', code);
    notifyListeners();
  }

  Future<void> setDarkTheme(bool value) async {
    await prefs.setBool('dark', value);
    notifyListeners();
  }

  Future<void> setCountry(String code) async {
    await prefs.setString('country', code);
    notifyListeners();
  }

  Future<void> setExam(String id) async {
    await prefs.setString('exam', id);
    notifyListeners();
  }

  /// Stores new progress and publishes the points gained.
  void update(Progress next) {
    final gained = next.score - progress.score;
    progress = next;
    prefs.setString(_key, jsonEncode(next.toMap()));
    final user = account.member;
    if (user != null) {
      // Offline writes are queued by Firestore, so these are not awaited.
      if (gained > 0) repo.addPoints(user.uid, displayName, gained).catchError(_log);
      if (_synced) repo.saveProgress(user.uid, next, displayName, user.email).catchError(_log);
    }
    notifyListeners();
  }

  void _log(Object e) => debugPrint('Sync failed: $e');

  /// Merges guest and server progress into the signed-in account.
  Future<void> sync() async {
    final user = account.member;
    if (user == null) return;
    var merged = _local(_key);
    if (prefs.containsKey('progress_guest')) {
      merged = merged.merge(_local('progress_guest'));
      await prefs.remove('progress_guest');
    }
    progress = merged.expire(DateTime.now());
    await prefs.setString(_key, jsonEncode(progress.toMap()));
    notifyListeners();
    try {
      final remote = await repo.loadProgress(user.uid);
      if (account.member?.uid != user.uid) return;
      if (remote != null) progress = progress.merge(remote).expire(DateTime.now());
      _synced = true;
      await prefs.setString(_key, jsonEncode(progress.toMap()));
      await repo.saveProgress(user.uid, progress, displayName, user.email);
    } catch (e) {
      _log(e);
    }
    notifyListeners();
  }

  /// Guests read content through an anonymous session. Failures surface later as load errors.
  Future<void> ensureSession() async {
    try {
      await account.signInAsGuest();
    } catch (e) {
      debugPrint('Guest session failed: $e');
    }
  }

  Future<void> continueAsGuest() async {
    await account.signInAsGuest();
    await prefs.setBool('guest', true);
    progress = _local(_key).expire(DateTime.now());
    notifyListeners();
  }

  Future<void> signIn({required bool apple}) async {
    await (apple ? account.signInWithApple() : account.signInWithGoogle());
    await prefs.setBool('guest', false);
    _synced = false;
    await sync();
  }

  Future<void> signOut() async {
    await account.signOut();
    _synced = false;
    await prefs.setBool('guest', false);
    progress = const Progress();
    notifyListeners();
  }

  Future<void> deleteAccount() async {
    final uid = account.member?.uid;
    if (uid == null) return;
    _synced = false; // never write data back while deleting it
    await account.delete(repo.deleteUserData);
    await prefs.remove('progress_$uid');
    await signOut();
  }
}
