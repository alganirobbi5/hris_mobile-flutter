import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hris_mobile/services/absen_polling_service.dart';
import 'package:hris_mobile/services/app_session.dart';
import 'package:hris_mobile/services/notification_service.dart';
import 'package:hris_mobile/widgets/app_toast.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('tipe toast ditebak dari isi pesan', () {
    expect(AppToast.typeFromMessage('Pengajuan cuti berhasil dikirim'),
        AppToastType.success);
    expect(AppToast.typeFromMessage('Gagal terhubung ke server'),
        AppToastType.error);
    expect(AppToast.typeFromMessage('Tanggal mulai harus dipilih'),
        AppToastType.warning);
    expect(AppToast.typeFromMessage('Info kuota cuti'), AppToastType.info);
  });

  test('jadwal notifikasi memakai jam tetap yang valid', () {
    expect(AppNotificationService.defaultCheckIn, '08:00');
    expect(AppNotificationService.defaultCheckOut, '17:00');
    expect(AppNotificationService.checkInId, 1001);
    expect(AppNotificationService.checkOutId, 1002);
  });

  test('tidak ada error saat notifikasi dipanggil di lingkungan test', () async {
    await AppNotificationService.initialize();
    await AppNotificationService.scheduleDefaultReminders();
    await AppNotificationService.cancelReminders();
    await AppNotificationService.showAttendanceReminderNow(
      title: 'Tes',
      body: 'Tes notifikasi',
    );
  });

  test('HR hanya menerima absen dan pengumuman', () {
    for (final String type in <String>[
      'attendance',
      'attendance_self',
      'announcement',
    ]) {
      expect(
        AbsenPollingService.bolehTampilkan(
          type: type,
          role: 'hr',
          isLeaveLeader: false,
        ),
        isTrue,
        reason: type,
      );
    }
    for (final String type in <String>[
      'leave_request',
      'izin_keluar',
      'login',
      'attendance_reminder',
    ]) {
      expect(
        AbsenPollingService.bolehTampilkan(
          type: type,
          role: 'hr',
          isLeaveLeader: false,
        ),
        isFalse,
        reason: type,
      );
    }
  });

  test('SLT menerima pengajuan cuti dan izin keluar', () {
    for (final String type in <String>[
      'attendance_self',
      'announcement',
      'leave_request',
      'izin_keluar',
      'izin_keluar_request',
    ]) {
      expect(
        AbsenPollingService.bolehTampilkan(
          type: type,
          role: 'employee',
          isLeaveLeader: true,
        ),
        isTrue,
        reason: type,
      );
    }
    expect(
      AbsenPollingService.bolehTampilkan(
        type: 'attendance',
        role: 'employee',
        isLeaveLeader: true,
      ),
      isFalse,
    );
    expect(
      AbsenPollingService.bolehTampilkan(
        type: 'login',
        role: 'employee',
        isLeaveLeader: true,
      ),
      isFalse,
    );
  });

  test('employee hanya menerima absen diri sendiri dan pengumuman', () {
    for (final String type in <String>['attendance_self', 'announcement']) {
      expect(
        AbsenPollingService.bolehTampilkan(
          type: type,
          role: 'employee',
          isLeaveLeader: false,
        ),
        isTrue,
        reason: type,
      );
    }
    for (final String type in <String>[
      'attendance',
      'leave_request',
      'izin_keluar',
      'login',
    ]) {
      expect(
        AbsenPollingService.bolehTampilkan(
          type: type,
          role: 'employee',
          isLeaveLeader: false,
        ),
        isFalse,
        reason: type,
      );
    }
  });

  test('notifikasi login tidak pernah ditampilkan', () {
    for (final String role in <String>[
      'employee',
      'hr',
      'admin',
      'super_admin',
    ]) {
      expect(
        AbsenPollingService.bolehTampilkan(
          type: 'login',
          role: role,
          isLeaveLeader: true,
        ),
        isFalse,
        reason: role,
      );
    }
  });

  test('hanya notifikasi hari ini yang ditampilkan', () {
    final String hariIni = LaporanTanggal.hariIni();
    expect(LaporanTanggal.adalahHariIni('$hariIni 07:15:03'), isTrue);
    expect(LaporanTanggal.adalahHariIni('${hariIni}T07:15:03'), isTrue);
    expect(LaporanTanggal.adalahHariIni(null), isFalse);
    expect(LaporanTanggal.adalahHariIni(''), isFalse);
    expect(LaporanTanggal.adalahHariIni('2020-01-01 07:15:03'), isFalse);
    expect(
      LaporanTanggal.tanggalNotifikasi('2026-12-02T00:15:03+07:00'),
      '2026-12-02',
    );
    expect(LaporanTanggal.tanggalNotifikasi('2026-12-01T17:15:03Z'), isNotNull);
  });

  test('polling notifikasi dipanggil untuk semua peran', () async {
    for (final String peran in <String>['employee', 'hr', 'super_admin']) {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'role': peran,
        'api_token': 'token-$peran',
        'user_id': 12,
      });
      AppSession.role = null;
      AppSession.isLeaveLeader = false;
      await AppSession.restore();
      final List<String> dipanggil = <String>[];
      final http.Client client = MockClient((http.Request request) async {
        if (request.url.path.endsWith('/notifications.php')) {
          dipanggil.add('notifications');
          return http.Response(
            jsonEncode(<String, dynamic>{
              'success': true,
              'data': <dynamic>[],
              'unread': 0,
            }),
            200,
          );
        }
        dipanggil.add('lainnya');
        return http.Response(
          jsonEncode(<String, dynamic>{'success': true, 'data': <dynamic>[]}),
          200,
        );
      });
      await AbsenPollingService.pollOnce(client: client);
      expect(dipanggil, contains('notifications'), reason: 'peran $peran');
      expect(dipanggil, isNot(contains('lainnya')), reason: 'peran $peran');
    }
  });
}
