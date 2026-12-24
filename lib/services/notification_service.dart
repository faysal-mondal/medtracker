import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tz;
import 'package:hive/hive.dart';
import '../models/models.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._();
  factory NotificationService() => _instance;
  NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;
    tz.initializeTimeZones();

    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iOS = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    const settings = InitializationSettings(android: android, iOS: iOS);

    await _plugin.initialize(settings,
        onDidReceiveNotificationResponse: _onNotifTap);

    if (!kIsWeb) {
      await _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
      await _plugin
          .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin>()
          ?.requestPermissions(alert: true, badge: true, sound: true);
    }

    _initialized = true;
  }

  void _onNotifTap(NotificationResponse response) {}

  /// Next time the phone's clock shows [hour]:[minute].
  ///
  /// `tz.local` is UTC unless it is set, so the time is worked out with the
  /// phone's own clock first and converted afterwards.
  static tz.TZDateTime nextOccurrence(int hour, int minute, {DateTime? now}) {
    final from = now ?? DateTime.now();
    var next = DateTime(from.year, from.month, from.day, hour, minute);
    if (next.isBefore(from)) {
      next = DateTime(from.year, from.month, from.day + 1, hour, minute);
    }
    return tz.TZDateTime.from(next, tz.local);
  }

  // ── Schedule all medicine notifications ─────────────────────────────────

  Future<void> scheduleAllMedicines() async {
    if (kIsWeb) return;
    await _plugin.cancelAll();

    final box         = Hive.box<Medicine>('medicines');
    final settingsBox = Hive.box('settings');
    final notifEnabled = (settingsBox.get('notif_medicine') as bool?) ?? true;
    if (!notifEnabled) return;

    final isBangla = (settingsBox.get('locale') as String?) == 'bn';

    for (final med in box.values.where((m) => m.isActive)) {
      for (int i = 0; i < med.times.length; i++) {
        final parts = med.times[i].split(':');
        if (parts.length < 2) continue;
        final hour   = int.tryParse(parts[0]) ?? 0;
        final minute = int.tryParse(parts[1]) ?? 0;

        final now = tz.TZDateTime.now(tz.local);

        // ── Exact time notification (with alarm sound) ──
        final exactTime = nextOccurrence(hour, minute);

        final exactTitle = isBangla ? '💊 ওষুধ খাওয়ার সময়!' : '💊 Medicine Time!';
        final exactBody  = isBangla
            ? '${med.name} ${med.dosage}${med.unit} এখনই খান'
            : 'Take ${med.name} ${med.dosage}${med.unit} now';

        final exactId = (med.id.hashCode.abs() % 50000) + i;
        await _scheduleDaily(
          exactId, exactTitle, exactBody, exactTime,
          isAlarm: true,
        );

        // ── 30 min before notification ──
        final notifEnabled30 = (settingsBox.get('notif_medicine') as bool?) ?? true;
        if (!notifEnabled30) continue;

        var reminderTime = exactTime.subtract(const Duration(minutes: 30));
        if (reminderTime.isBefore(now)) {
          reminderTime = reminderTime.add(const Duration(days: 1));
        }

        final remTitle = isBangla ? '⏰ ৩০ মিনিট পরে ওষুধ!' : '⏰ Medicine in 30 minutes!';
        final remBody  = isBangla
            ? '${med.name} ${med.dosage}${med.unit} খাওয়ার ৩০ মিনিট বাকি'
            : '${med.name} ${med.dosage}${med.unit} due in 30 minutes';

        final remId = (med.id.hashCode.abs() % 50000) + i + 10000;
        await _scheduleDaily(
          remId, remTitle, remBody, reminderTime,
          isAlarm: false,
        );
      }
    }
  }

  Future<void> _scheduleDaily(
    int id, String title, String body, tz.TZDateTime scheduledDate, {
    bool isAlarm = false,
  }) async {
    if (kIsWeb) return;
    try {
      await _plugin.zonedSchedule(
        id,
        title,
        body,
        scheduledDate,
        NotificationDetails(
          android: AndroidNotificationDetails(
            isAlarm ? 'medicine_alarm_channel' : 'medicine_reminder_channel',
            isAlarm ? 'Medicine Alarm' : 'Medicine Reminders',
            channelDescription: isAlarm
                ? 'Alarm when it is time to take medicine'
                : '30 minute advance medicine reminders',
            importance: isAlarm ? Importance.max : Importance.high,
            priority: isAlarm ? Priority.max : Priority.high,
            playSound: true,
            enableVibration: true,
            // Full screen intent for alarm-like behaviour on Android
            fullScreenIntent: isAlarm,
            sound: isAlarm
                ? const RawResourceAndroidNotificationSound('alarm')
                : null,
            icon: '@mipmap/ic_launcher',
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
            sound: isAlarm ? 'alarm.aiff' : null,
            interruptionLevel: isAlarm
                ? InterruptionLevel.timeSensitive
                : InterruptionLevel.active,
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    } catch (e) {
      debugPrint('Notification schedule error: $e');
    }
  }

  Future<void> showInstant({
    required int id,
    required String title,
    required String body,
  }) async {
    if (kIsWeb) return;
    await _plugin.show(
      id, title, body,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'medicine_alarm_channel', 'Medicine Alarm',
          importance: Importance.max, priority: Priority.max,
        ),
        iOS: DarwinNotificationDetails(presentAlert: true, presentSound: true),
      ),
    );
  }

  Future<void> cancelAll() async {
    if (kIsWeb) return;
    await _plugin.cancelAll();
  }
}
