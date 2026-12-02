import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'notification_service.dart';

class AttendanceReminderService {
  AttendanceReminderService._();

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static const int checkInReminderId = 1001;
  static const int checkOutReminderId = 1002;
  static bool _initialized = false;

  static Future<void> initialize() async {
    if (kIsWeb) return;
    if (_initialized) return;
    tz_data.initializeTimeZones();
    try {
      tz.setLocalLocation(tz.getLocation('Asia/Jakarta'));
    } catch (_) {
      tz.setLocalLocation(tz.local);
    }

    const AndroidInitializationSettings androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const DarwinInitializationSettings iosSettings =
        DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    const InitializationSettings settings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _plugin.initialize(settings);
    _initialized = true;
    await AppNotificationService.requestPermission();
  }

  static NotificationDetails get _details => const NotificationDetails(
        android: AndroidNotificationDetails(
          'attendance_reminder',
          'Pengingat Absensi',
          channelDescription: 'Pengingat absen masuk dan absen pulang',
          importance: Importance.high,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
          playSound: true,
          enableVibration: true,
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      );

  static tz.TZDateTime? _targetTodayPlusOneMinute(String hhmm) {
    final RegExpMatch? m =
        RegExp(r'^(\d{1,2}):(\d{2})').firstMatch(hhmm.trim());
    if (m == null) return null;
    final int hour = int.tryParse(m.group(1) ?? '') ?? -1;
    final int minute = int.tryParse(m.group(2) ?? '') ?? -1;
    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return null;
    final tz.TZDateTime now = tz.TZDateTime.now(tz.local);
    final tz.TZDateTime base =
        tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
    final tz.TZDateTime target = base.add(const Duration(minutes: 1));
    if (!target.isAfter(now)) return null;
    return target;
  }

  static Future<void> syncDailyReminders({
    required bool isLoggedIn,
    required String workStartTime,
    required String workEndTime,
    required bool hasClockIn,
    required bool hasClockOut,
  }) async {
    if (kIsWeb) return;
    try {
      await initialize();
      if (!_initialized) return;

      if (!isLoggedIn) {
        await cancelAllReminders();
        return;
      }

      // Absen Masuk (ID 1001)
      if (hasClockIn) {
        await _plugin.cancel(checkInReminderId);
      } else {
        final tz.TZDateTime? target = _targetTodayPlusOneMinute(workStartTime);
        if (target != null) {
          await _plugin.zonedSchedule(
            checkInReminderId,
            'Peringatan Absen Masuk',
            'Sudah lewat jam mulai kerja ($workStartTime). Segera lakukan absen masuk sekarang.',
            target,
            _details,
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            uiLocalNotificationDateInterpretation:
                UILocalNotificationDateInterpretation.absoluteTime,
          );
        } else {
          await _plugin.cancel(checkInReminderId);
        }
      }

      // Absen Keluar (ID 1002)
      if (!hasClockIn || hasClockOut) {
        await _plugin.cancel(checkOutReminderId);
      } else {
        final tz.TZDateTime? target = _targetTodayPlusOneMinute(workEndTime);
        if (target != null) {
          await _plugin.zonedSchedule(
            checkOutReminderId,
            'Peringatan Absen Keluar',
            'Sudah lewat jam selesai kerja ($workEndTime). Jangan lupa lakukan absen keluar.',
            target,
            _details,
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            uiLocalNotificationDateInterpretation:
                UILocalNotificationDateInterpretation.absoluteTime,
          );
        } else {
          await _plugin.cancel(checkOutReminderId);
        }
      }
    } catch (e) {
      debugPrint('Gagal sinkron pengingat absen: $e');
    }
  }

  static Future<void> cancelAllReminders() async {
    if (kIsWeb) return;
    try {
      await initialize();
      if (!_initialized) return;
      await _plugin.cancel(checkInReminderId);
      await _plugin.cancel(checkOutReminderId);
    } catch (e) {
      debugPrint('Gagal membatalkan pengingat absen: $e');
    }
  }
}
