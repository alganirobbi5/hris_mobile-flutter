import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// Notifikasi lokal aplikasi untuk pengumuman dan pengajuan cuti/izin keluar.
/// Pengajuan hanya ditampilkan untuk Head/Atasan Divisi dan HR (lihat AbsenPollingService);
/// fitur lain memakai tampilan di dalam aplikasi.
class AppNotificationService {
  AppNotificationService._();

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static const int checkInId = 1001;
  static const int checkOutId = 1002;

  static bool _initialized = false;
  static bool _permissionGranted = false;

  static bool get _supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  static Future<void> initialize() async {
    if (_initialized || !_supported) return;

    try {
      await _initializePlatform();
    } catch (e) {
      debugPrint('Notifikasi lokal tidak tersedia: $e');
    }
  }

  static Future<void> _initializePlatform() async {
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

    await _plugin.initialize(
      settings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {},
    );
    _initialized = true;
  }

  static Future<bool> requestPermission() async {
    if (!_supported || !_initialized) return false;
    try {
      return await _requestPermissionPlatform();
    } catch (e) {
      debugPrint('Gagal meminta izin notifikasi: $e');
      return false;
    }
  }

  static Future<bool> _requestPermissionPlatform() async {
    if (defaultTargetPlatform != TargetPlatform.android) {
      final bool? granted = await _plugin
          .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin>()
          ?.requestPermissions(alert: true, badge: true, sound: true);
      return granted ?? false;
    }

    final AndroidFlutterLocalNotificationsPlugin? android =
        _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    final bool? granted = await android?.requestNotificationsPermission();
    if (granted == true) return true;

    final PermissionStatus status = await Permission.notification.request();
    return status.isGranted;
  }

  static const NotificationDetails _announcementDetails =
      NotificationDetails(
    android: AndroidNotificationDetails(
      'announcement',
      'Pengumuman',
      channelDescription: 'Pengumuman baru dari HR dan super admin',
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

  static Future<void> showAnnouncement({
    required String title,
    required String body,
  }) async {
    if (!_supported) return;
    await initialize();
    if (!_initialized) return;
    if (!await _ensurePermission()) return;
    try {
      await _plugin.show(
        4001,
        title,
        body,
        _announcementDetails,
        payload: 'announcement',
      );
    } catch (e) {
      debugPrint('Gagal menampilkan notifikasi: $e');
    }
  }

  static const NotificationDetails _pengajuanDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      'pengajuan_hr',
      'Pengajuan Cuti & Izin',
      channelDescription: 'Pengajuan cuti dan izin keluar baru untuk Head/Atasan Divisi dan HR',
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

  /// Notifikasi pengajuan cuti/izin keluar. [id] memakai id notifikasi server
  /// agar beberapa pengajuan tidak saling menimpa.
  static Future<void> showPengajuan({
    required int id,
    required String title,
    required String body,
  }) async {
    if (!_supported) return;
    await initialize();
    if (!_initialized) return;
    if (!await _ensurePermission()) return;
    try {
      await _plugin.show(
        100000 + id,
        title,
        body,
        _pengajuanDetails,
        payload: 'pengajuan',
      );
    } catch (e) {
      debugPrint('Gagal menampilkan notifikasi pengajuan: $e');
    }
  }

  static Future<bool> _ensurePermission() async {
    if (_permissionGranted) return true;
    final bool allowed = await requestPermission();
    if (allowed) _permissionGranted = true;
    return allowed;
  }

  /// Membersihkan pengingat absensi yang mungkin masih terjadwal dari versi
  /// aplikasi sebelumnya.
  static Future<void> cancelReminders() async {
    if (!_supported) return;
    await initialize();
    if (!_initialized) return;
    try {
      await _plugin.cancel(checkInId);
      await _plugin.cancel(checkOutId);
    } catch (e) {
      debugPrint('Gagal membatalkan notifikasi: $e');
    }
  }
}
