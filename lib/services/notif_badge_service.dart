import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Menyimpan fitur mana yang punya data baru (pin merah) hingga dibaca.
///
/// Kunci fitur dipakai bersama oleh menu, navigasi bawah, dan halaman agar
/// pin hilang otomatis ketika halaman fitur dibuka.
class NotifBadgeService {
  NotifBadgeService._();

  static const String _prefKey = 'notif_badge_unread';
  static const Set<String> _fiturDikenal = <String>{
    'cuti',
    'izin',
    'pengumuman',
    'tiket_hr',
    'medical',
    'pay_slip',
    'performance',
    'route_plan',
    'chat',
    'absen',
    'resign',
    'regulasi',
    'divisi',
    'karyawan',
  };

  /// Fitur yang masih punya data baru.
  static final ValueNotifier<Set<String>> unread =
      ValueNotifier<Set<String>>(<String>{});

  static bool _sudahMuat = false;

  /// Pemetaan tipe notifikasi backend ke kunci fitur.
  static String? fiturDariTipe(String type) {
    switch (type.trim().toLowerCase()) {
      case 'leave_request':
      case 'cuti':
      case 'izin_keluar':
      case 'izin_keluar_request':
        return 'cuti';
      case 'announcement':
      case 'pengumuman':
        return 'pengumuman';
      case 'hr_ticket':
      case 'tiket_hr':
        return 'tiket_hr';
      case 'medical_claim':
      case 'medical':
        return 'medical';
      case 'pay_slip':
      case 'payslip':
        return 'pay_slip';
      case 'performance':
        return 'performance';
      case 'room_chat':
      case 'chat':
        return 'chat';
      case 'attendance':
      case 'attendance_self':
      case 'attendance_reminder':
        return 'absen';
      case 'resign':
      case 'resign_request':
        return 'resign';
      case 'company_regulation':
      case 'regulation':
      case 'regulasi':
        return 'regulasi';
      case 'route_plan':
      case 'plan_rute':
        return 'route_plan';
      default:
        return null;
    }
  }

  static Future<void> load() async {
    if (_sudahMuat) return;
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final List<String> tersimpan =
          prefs.getStringList(_prefKey) ?? const <String>[];
      unread.value = tersimpan.where(_fiturDikenal.contains).toSet();
    } catch (_) {
      unread.value = <String>{};
    }
    _sudahMuat = true;
  }

  static Future<void> _simpan() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_prefKey, unread.value.toList()..sort());
    } catch (_) {}
  }

  /// Menandai fitur punya data baru.
  static Future<void> tandai(String fitur) async {
    if (!_fiturDikenal.contains(fitur) || unread.value.contains(fitur)) {
      return;
    }
    unread.value = <String>{...unread.value, fitur};
    await _simpan();
  }

  /// Menandai tipe notifikasi dari server.
  static Future<void> tandaiTipe(String type) async {
    final String? fitur = fiturDariTipe(type);
    if (fitur != null) await tandai(fitur);
  }

  /// Menghapus pin setelah halaman fitur dibaca.
  static Future<void> tandaiDibaca(String fitur) async {
    if (!unread.value.contains(fitur)) return;
    unread.value = <String>{...unread.value}..remove(fitur);
    await _simpan();
  }

  /// Menghapus semua pin, mis. setelah "Tandai semua dibaca" di notifikasi.
  static Future<void> tandaiSemuaDibaca() async {
    if (unread.value.isEmpty) return;
    unread.value = <String>{};
    await _simpan();
  }
}
