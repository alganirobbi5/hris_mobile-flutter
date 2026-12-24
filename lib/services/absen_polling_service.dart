import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../config/api_config.dart';
import '../services/app_session.dart';
import '../services/notif_badge_service.dart';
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
    final int? userId = await AppSession.resolveUserId();
    final String userKey = userId?.toString() ?? '';
    if (_tanggalSeen == hariIni &&
        prefs.getString(_seenUserKey) == userKey) {
      return;
    }
    if (userKey.isEmpty) {
      // Identitas belum termuat (mis. tepat setelah aplikasi dibuka): jangan
      // hapus daftar yang sudah dilihat agar notifikasi tidak tampil ulang.
      final List<String>? tersimpan = prefs.getStringList(_seenNotifKey);
      _seenNotif = tersimpan == null
          ? <int>{}
          : tersimpan.map(int.tryParse).whereType<int>().toSet();
      _tanggalSeen = hariIni;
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
      await _pollNotifications(httpClient, headers, prefs);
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
  ) async {
    final http.Response response = await client
        .get(
          ApiConfig.uri('notifications.php'),
          headers: headers,
        )
        .timeout(const Duration(seconds: 10));
    if (response.statusCode == 401) {
      Map<String, dynamic> isi = <String, dynamic>{};
      try {
        final dynamic d = jsonDecode(response.body);
        if (d is Map<String, dynamic>) isi = d;
      } catch (_) {}
      await AppSession.handleSessionExpired(
        message: isi['message']?.toString(),
        perangkatLain: isi['code']?.toString() == 'SESSION_REPLACED',
      );
      return;
    }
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
            !row.sudahDibaca &&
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

    for (final _NotifRow row in baru) {
      _seenNotif.add(row.id);
      await NotifBadgeService.tandaiTipe(row.type);
      // Simpan segera agar tidak tampil ulang bila aplikasi berhenti mendadak.
      await _simpanSeen(prefs);
      await _tampilkanNotifikasi(row);
      // Tandai dibaca di server supaya tidak dikirim lagi di perangkat lain
      // atau setelah data aplikasi dibersihkan.
      await _tandaiDibaca(client, headers, row.id);
    }
  }

  static Future<void> _simpanSeen(SharedPreferences prefs) =>
      prefs.setStringList(
        _seenNotifKey,
        _seenNotif.map((int id) => id.toString()).toList(),
      );

  static Future<void> _tandaiDibaca(
    http.Client client,
    Map<String, String> headers,
    int id,
  ) async {
    try {
      await client
          .post(
            ApiConfig.uri('notifications.php'),
            headers: headers,
            body: jsonEncode(<String, dynamic>{
              'action': 'mark_read',
              'id': id,
            }),
          )
          .timeout(const Duration(seconds: 8));
    } catch (_) {
      // Gagal menandai dibaca tidak boleh mengganggu aplikasi.
    }
  }

  /// Tipe notifikasi pengajuan cuti/izin keluar dari backend.
  static bool isPengajuanType(String type) {
    final String normalized = type.trim().toLowerCase();
    return normalized == 'leave_request' ||
        normalized == 'izin_keluar' ||
        normalized == 'izin_keluar_request';
  }

  /// Pengumuman selalu ditampilkan; pengajuan cuti/izin keluar hanya untuk
  /// Head/Atasan Divisi (leader cuti) dan HR.
  static bool bolehTampilkan({
    required String type,
    bool isHr = false,
    bool isLeader = false,
  }) {
    final String normalized = type.trim().toLowerCase();
    if (normalized == 'announcement') return true;
    if (isPengajuanType(normalized)) return isHr || isLeader;
    return false;
  }

  static Future<void> _tampilkanNotifikasi(_NotifRow row) async {
    final String type = row.type.trim().toLowerCase();
    if (type == 'announcement') {
      await AppNotificationService.showAnnouncement(
        title: row.title,
        body: row.message,
      );
      PengumumanService.notifyPerubahan();
      return;
    }
    if (!isPengajuanType(type)) return;

    final String? role = await AppSession.resolveRole();
    final bool isLeader = await AppSession.resolveIsLeaveLeader();
    final bool isHr = AppSession.isHrRole(role);
    if (!bolehTampilkan(type: type, isHr: isHr, isLeader: isLeader)) return;

    await AppNotificationService.showPengajuan(
      id: row.id,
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
    this.readAt,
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
      readAt: (json['read_at'] ?? json['readAt'])?.toString().trim(),
    );
  }

  bool get sudahDibaca => (readAt ?? '').isNotEmpty;

  final int id;
  final String title;
  final String message;
  final String type;
  final int? relatedEntityId;
  final String? createdAt;
  final String? readAt;
}
