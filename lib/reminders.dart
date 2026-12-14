import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'strings.dart';

/// A daily on-device reminder, at a chosen hour or around when the user usually plays.
class Reminders {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  static const minHour = 8, maxHour = 22, defaultHour = 19;

  static bool enabled(SharedPreferences p) => p.getBool('reminders') ?? false;

  /// The hour picked by the user, or -1 for automatic.
  static int manualHour(SharedPreferences p) => p.getInt('reminder_hour') ?? -1;

  static int hour(SharedPreferences p) {
    final manual = manualHour(p);
    if (manual >= 0) return manual.clamp(minHour, maxHour);
    final recent = [for (final h in p.getStringList('quiz_hours') ?? const <String>[]) ?int.tryParse(h)];
    if (recent.length < 3) return defaultHour;
    return (recent.reduce((a, b) => a + b) / recent.length).round().clamp(minHour, maxHour);
  }

  static Future<void> recordQuiz(SharedPreferences p) async {
    final hours = [...?p.getStringList('quiz_hours'), '${DateTime.now().hour}'];
    await p.setStringList('quiz_hours', hours.length > 7 ? hours.sublist(hours.length - 7) : hours);
    if (enabled(p)) await schedule(p);
  }

  static Future<void> _init() async {
    if (_ready) return;
    tzdata.initializeTimeZones();
    await _plugin.initialize(
        settings: const InitializationSettings(
            iOS: DarwinInitializationSettings(
                requestAlertPermission: false,
                requestBadgePermission: false,
                requestSoundPermission: false)));
    _ready = true;
  }

  /// Turns the reminder on; false when the user refused notifications.
  static Future<bool> enable(SharedPreferences p) async {
    await _init();
    final allowed = await _plugin
        .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()
        ?.requestPermissions(alert: true, sound: true);
    if (allowed != true) return false;
    await p.setBool('reminders', true);
    await schedule(p);
    return true;
  }

  static Future<void> schedule(SharedPreferences p) async {
    await _init();
    final now = DateTime.now();
    var at = DateTime(now.year, now.month, now.day, hour(p));
    if (!at.isAfter(now)) at = DateTime(now.year, now.month, now.day + 1, hour(p));
    await _plugin.zonedSchedule(
      id: 1,
      title: t('notif_quiz_title'),
      body: t('notif_quiz_body'),
      scheduledDate: tz.TZDateTime.from(at, tz.UTC),
      notificationDetails: const NotificationDetails(iOS: DarwinNotificationDetails()),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  static Future<void> disable(SharedPreferences p) async {
    await p.setBool('reminders', false);
    await _init();
    await _plugin.cancel(id: 1);
  }
}
