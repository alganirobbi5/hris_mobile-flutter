import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../config/api_config.dart';
import '../services/app_session.dart';
import '../services/notification_service.dart';
import '../services/pengumuman_service.dart';

class AbsenPollingService {
  AbsenPollingService._();

  static const String _seenNotifKey = 'hr_notification_seen_ids';
  static const String _seenTanggalKey = 'hr_notification_seen_tanggal';
  static const String _seenUserKey = 'hr_notification_seen_user';
  static Set<int> _seenNotif = <int>{};
  static bool _running = false;
  static bool _loaded = false;
  static String? _tanggalSeen;

  static Future<void> loadSeen() async {
    if (_loaded) return;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await _syncSeen(prefs);
    _loaded = true;
  }

  static Future<void> _syncSeen(SharedPreferences prefs) async {
    final String hariIni = LaporanTanggal.hariIni();
    final String? userId = await AppSession.resolveUserId();
    final String userKey = userId?.toString() ?? '';
    if (_tanggalSeen == hariIni &&
        prefs.getString(_seenUserKey) == userKey) {
      return;
    }
    _tanggalSeen = hariIni;
    if (prefs.getString(_seenTanggalKey) != hariIni ||
        prefs.getString(_seenUserKey) != userKey) {
      _seenNotif = <int>{};
      await prefs.remove(_seenNotifKey);
      await prefs.setString(_seenTanggalKey, hariIni);
      await prefs.setString(_seenUserKey, userKey);
      return;
    }
    final List<String>? savedNotif = prefs.getStringList(_seenNotifKey);
    _seenNotif = savedNotif == null
        ? <int>{}
        : savedNotif.map(int.tryParse).whereType<int>().toSet();
  }

  static Future<void> pollOnce({http.Client? client}) async {
    if (_running) return;
    final String? role = await AppSession.resolveRole();
    if (role == null || role.isEmpty) return;

    _running = true;
    final http.Client httpClient = client ?? http.Client();
    try {
      await loadSeen();
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await _syncSeen(prefs);
      final String? token = await AppSession.resolveToken();
      final Map<String, String> headers = ApiConfig.authHeaders(token);
      await _pollNotifications(httpClient, headers, prefs, role);
    } catch (_) {
      // Polling gagal tidak boleh mengganggu aplikasi.
    } finally {
      _running = false;
    }
  }

  static Future<void> _pollNotifications(
    http.Client client,
    Map<String, String> headers,
    SharedPreferences prefs,
    String role,
  ) async {
    final http.Response response = await client
        .get(
          ApiConfig.uri('notifications.php'),
          headers: headers,
        )
        .timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) return;

    final dynamic decoded = jsonDecode(response.body);
    final dynamic raw = decoded is Map<String, dynamic>
        ? (decoded['data'] ?? decoded['notifications'])
        : decoded;
    if (raw is! List) return;

    List<_NotifRow> baru = raw
        .whereType<Map<String, dynamic>>()
        .map(_NotifRow.fromJson)
        .where((_NotifRow row) =>
            row.id > 0 &&
            !_seenNotif.contains(row.id) &&
            LaporanTanggal.adalahHariIni(row.createdAt))
        .toList();
    if (baru.isEmpty) return;

    final bool adaPengumuman = baru.any(
      (_NotifRow row) =>
          row.type == 'announcement' && row.relatedEntityId != null,
    );
    if (adaPengumuman) {
      try {
        final List<PengumumanItem> pengumuman =
            await PengumumanService.fetch(client: client);
        final Set<int> idAktif = pengumuman
            .where((PengumumanItem item) => item.id != null)
            .map((PengumumanItem item) => item.id!)
            .toSet();
        baru = baru.where((_NotifRow row) {
          if (row.type != 'announcement' || row.relatedEntityId == null) {
            return true;
          }
          return idAktif.contains(row.relatedEntityId);
        }).toList();
      } catch (_) {}
    }
    if (baru.isEmpty) return;

    final bool isLeaveLeader = await AppSession.resolveIsLeaveLeader();
    for (final _NotifRow row in baru) {
      _seenNotif.add(row.id);
      await _tampilkanNotifikasi(row, role, isLeaveLeader);
    }

    await prefs.setStringList(
      _seenNotifKey,
      _seenNotif.map((int id) => id.toString()).toList(),
    );
  }

  static bool bolehTampilkan({
    required String type,
    required String role,
    required bool isLeaveLeader,
  }) {
    final String t = type.trim().toLowerCase();
    final String r = role.trim().toLowerCase();
    if (r == 'super_admin') return t == 'announcement';
    final bool hr = r == 'hr' || r == 'admin';

    switch (t) {
      case 'attendance':
        return hr;
      case 'attendance_self':
      case 'announcement':
        return true;
      case 'leave_request':
      case 'izin_keluar':
      case 'izin_keluar_request':
        return isLeaveLeader;
      default:
        return false;
    }
  }

  static Future<void> _tampilkanNotifikasi(
    _NotifRow row,
    String role,
    bool isLeaveLeader,
  ) async {
    final String type = row.type.trim().toLowerCase();
    if (!bolehTampilkan(
      type: type,
      role: role,
      isLeaveLeader: isLeaveLeader,
    )) {
      return;
    }

    if (type == 'attendance') {
      await AppNotificationService.showHrAttendance(
        id: 2000 + row.id,
        title: row.title,
        body: row.message,
      );
      return;
    }
    if (type == 'attendance_self') {
      await AppNotificationService.showAttendanceReminderNow(
        id: 6000 + row.id,
        title: row.title,
        body: row.message,
      );
      return;
    }
    if (type == 'announcement') {
      await AppNotificationService.showAnnouncement(
        title: row.title,
        body: row.message,
      );
      PengumumanService.notifyPerubahan();
      return;
    }
    await AppNotificationService.showLeaveStatus(
      title: row.title,
      body: row.message,
    );
  }
}

class LaporanTanggal {
  static String hariIni() {
    final DateTime now = DateTime.now().toUtc().add(const Duration(hours: 7));
    return _tanggal(now);
  }

  static bool adalahHariIni(String? createdAt) {
    final String? tanggal = tanggalNotifikasi(createdAt);
    return tanggal != null && tanggal == hariIni();
  }

  static String? tanggalNotifikasi(String? createdAt) {
    if (createdAt == null) return null;
    final String value = createdAt.trim();
    if (value.isEmpty) return null;
    final RegExpMatch? match =
        RegExp(r'^(\d{4}-\d{2}-\d{2})(.*)$').firstMatch(value);
    if (match == null) return null;
    final String tanggal = match.group(1) ?? '';
    final String sisa = match.group(2) ?? '';
    if (sisa.isEmpty || sisa.startsWith(' ')) return tanggal;
    final DateTime? parsed = DateTime.tryParse(value);
    if (parsed == null) return tanggal;
    return _tanggal(parsed.toUtc().add(const Duration(hours: 7)));
  }

  static String _tanggal(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';
}

class _NotifRow {
  const _NotifRow({
    required this.id,
    required this.title,
    required this.message,
    required this.type,
    this.relatedEntityId,
    this.createdAt,
  });

  factory _NotifRow.fromJson(Map<String, dynamic> json) {
    return _NotifRow(
      id: int.tryParse(
            (json['id'] ?? json['notification_id'])?.toString() ?? '',
          ) ??
          0,
      title: (json['title'] ?? 'Notifikasi').toString().trim(),
      message: (json['message'] ?? '').toString().trim(),
      type: (json['type'] ?? 'general').toString().trim(),
      relatedEntityId: int.tryParse(
        (json['related_entity_id'] ?? json['entity_id'])?.toString() ?? '',
      ),
      createdAt: (json['created_at'] ??
              json['createdAt'] ??
              json['timestamp'] ??
              json['waktu'])
          ?.toString()
          .trim(),
    );
  }

  final int id;
  final String title;
  final String message;
  final String type;
  final int? relatedEntityId;
  final String? createdAt;
}
