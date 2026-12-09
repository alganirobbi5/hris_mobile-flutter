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

  test('tidak ada error saat notifikasi dipanggil di lingkungan test', () async {
    await AppNotificationService.initialize();
    await AppNotificationService.cancelReminders();
    await AppNotificationService.showAnnouncement(
      title: 'Pengumuman',
      body: 'Tes notifikasi pengumuman',
    );
  });

  test('pengumuman selalu tampil, pengajuan cuti/izin hanya untuk SLT dan HR',
      () {
    expect(AbsenPollingService.bolehTampilkan(type: 'announcement'), isTrue);

    for (final String type in <String>[
      'leave_request',
      'izin_keluar',
      'izin_keluar_request',
    ]) {
      expect(
        AbsenPollingService.bolehTampilkan(type: type),
        isFalse,
        reason: '$type tanpa role',
      );
      expect(
        AbsenPollingService.bolehTampilkan(type: type, isHr: true),
        isTrue,
        reason: 'HR $type',
      );
      expect(
        AbsenPollingService.bolehTampilkan(type: type, isLeader: true),
        isTrue,
        reason: 'SLT $type',
      );
    }

    for (final String type in <String>[
      'attendance',
      'attendance_self',
      'attendance_reminder',
      'login',
      'general',
    ]) {
      expect(
        AbsenPollingService.bolehTampilkan(
          type: type,
          isHr: true,
          isLeader: true,
        ),
        isFalse,
        reason: type,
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

  test('notifikasi yang sudah dibaca tidak diulang dan yang baru ditandai', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'role': 'hr',
      'api_token': 'token-notif',
      'user_id': 99,
    });
    AppSession.role = null;
    AppSession.userId = null;
    await AppSession.restore();

    final String hariIni = LaporanTanggal.hariIni();
    final List<Map<String, dynamic>> ditandai = <Map<String, dynamic>>[];
    final http.Client client = MockClient((http.Request request) async {
      if (request.url.path.endsWith('/notifications.php')) {
        if (request.method == 'POST') {
          ditandai.add(jsonDecode(request.body) as Map<String, dynamic>);
          return http.Response(
            jsonEncode(<String, dynamic>{'success': true}),
            200,
          );
        }
        return http.Response(
          jsonEncode(<String, dynamic>{
            'success': true,
            'data': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 9001,
                'title': 'Sudah dilihat',
                'message': 'lama',
                'type': 'general',
                'created_at': '$hariIni 07:00:00',
                'read_at': '$hariIni 07:05:00',
              },
              <String, dynamic>{
                'id': 9002,
                'title': 'Baru',
                'message': 'baru',
                'type': 'general',
                'created_at': '$hariIni 07:10:00',
                'read_at': null,
              },
            ],
          }),
          200,
        );
      }
      return http.Response(jsonEncode(<String, dynamic>{'success': true}), 200);
    });

    await AbsenPollingService.pollOnce(client: client);

    expect(ditandai, hasLength(1));
    expect(ditandai.single['id'], 9002);
    expect(ditandai.single['action'], 'mark_read');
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
