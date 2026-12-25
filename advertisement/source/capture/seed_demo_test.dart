// Mengisi server percobaan LOKAL dengan perusahaan contoh untuk rekaman iklan.
// Semua nama fiktif. Jangan dijalankan ke server produksi.
// ignore_for_file: avoid_print, invalid_use_of_visible_for_testing_member
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hris_mobile/config/api_config.dart';
import 'package:hris_mobile/services/app_session.dart';
import 'package:hris_mobile/services/avatar_service.dart';
import 'package:hris_mobile/services/employee_request.dart';
import 'package:hris_mobile/services/holidays_service.dart';
import 'package:hris_mobile/services/hr_ticket_service.dart';
import 'package:hris_mobile/services/karyawan_service.dart';
import 'package:hris_mobile/services/leave_balance.dart';
import 'package:hris_mobile/services/location_service.dart';
import 'package:hris_mobile/services/room_chat_service.dart';
import 'package:hris_mobile/services/super_admin_service.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

const String kode = 'DGN-2026';
final String sandi = Platform.environment['SANDI_UJI']!;
// Jam kerja contoh; dibuat setelah jam rekaman supaya absennya tepat waktu.
const String jamMasuk = '10:00', jamPulang = '18:00';
final List<int> pdf = utf8.encode('%PDF-1.4\ncontoh\n%%EOF');

Future<void> masuk(String user, [String k = kode]) async {
  final http.Response r = await http.post(
    ApiConfig.uri('login.php'),
    headers: <String, String>{'Content-Type': 'application/json'},
    body: jsonEncode(<String, String>{
      'username': user,
      'password': sandi,
      'company_code': k,
    }),
  );
  if (r.statusCode != 200) throw 'login $user ${r.statusCode} ${r.body}';
  await AppSession.clear();
  SharedPreferences.setMockInitialValues(<String, Object>{});
  await AppSession.setFromLogin(jsonDecode(r.body) as Map<String, dynamic>);
}

Future<dynamic> api(String path, [Object? body]) async {
  final String? t = await AppSession.resolveToken();
  final Uri u = ApiConfig.uri(path);
  final http.Response r = body == null
      ? await http.get(u, headers: ApiConfig.authHeaders(t))
      : await http.post(u,
          headers: ApiConfig.authHeaders(t), body: jsonEncode(body));
  if (r.statusCode > 299) print('! $path ${r.statusCode} ${r.body}');
  return jsonDecode(r.body);
}

Future<void> form(String path, Map<String, dynamic> f, String field,
    {String nama = 'dokumen.pdf'}) async {
  final http.MultipartRequest q =
      http.MultipartRequest('POST', ApiConfig.uri(path))
        ..headers.addAll(
            ApiConfig.authHeadersMultipart(await AppSession.resolveToken()))
        ..fields.addAll(f.map((String k, dynamic v) => MapEntry(k, '$v')))
        ..files.add(http.MultipartFile.fromBytes(field, pdf, filename: nama));
  final http.Response r = await http.Response.fromStream(await q.send());
  if (r.statusCode > 299) print('! $path ${r.statusCode} ${r.body}');
}

List<dynamic> isi(dynamic d) => (d is Map
    ? (d['data'] is List ? d['data'] : d['items'] ?? <dynamic>[])
    : d) as List<dynamic>;

String tgl(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

// nama, divisi, departemen, jabatan, foto
const List<List<String>> orang = <List<String>>[
  <String>['Hendra', 'Wijaya', 'ICT', 'Aplikasi', 'Direktur Utama', '01-andi'],
  <String>['Nadia', 'Putri', 'Marketing', 'Digital', 'Head Marketing', '06-nadia'],
  <String>['Laras', 'Pratiwi', 'Marketing', 'Digital', 'Staff Marketing', '08-laras'],
  <String>['Fajar', 'Hidayat', 'ICT', 'Aplikasi', 'Head ICT', '07-fajar'],
  <String>['Dimas', 'Arya', 'ICT', 'Jaringan', 'Staff ICT', '05-dimas'],
  <String>['Budi', 'Santoso', 'Operasional', 'Gudang', 'Head Operasional', '03-budi'],
  <String>['Rina', 'Wulandari', 'Keuangan', 'Akunting', 'Head Keuangan', '04-rina'],
  <String>['Yoga', 'Pratama', 'Marketing', 'Digital', 'Staff Marketing', ''],
  <String>['Intan', 'Permata', 'Marketing', 'Event', 'Staff Marketing', ''],
  <String>['Galih', 'Ramadhan', 'Marketing', 'Event', 'Staff Marketing', ''],
  <String>['Tiara', 'Anggun', 'Marketing', 'Event', 'Staff Marketing', ''],
  <String>['Reza', 'Mahendra', 'ICT', 'Aplikasi', 'Staff ICT', ''],
  <String>['Putra', 'Nugroho', 'ICT', 'Aplikasi', 'Staff ICT', ''],
  <String>['Wulan', 'Safitri', 'ICT', 'Jaringan', 'Staff ICT', ''],
  <String>['Agus', 'Setiawan', 'Operasional', 'Gudang', 'Staff Operasional', ''],
  <String>['Bayu', 'Saputra', 'Operasional', 'Gudang', 'Staff Operasional', ''],
  <String>['Citra', 'Lestari', 'Operasional', 'Pengiriman', 'Staff Operasional', ''],
  <String>['Eko', 'Prasetyo', 'Operasional', 'Pengiriman', 'Staff Operasional', ''],
  <String>['Maya', 'Kartika', 'Keuangan', 'Akunting', 'Staff Keuangan', ''],
  <String>['Vina', 'Oktavia', 'Keuangan', 'Perpajakan', 'Staff Keuangan', ''],
];

void main() {
  test('isi data contoh', () async {
    if (!ApiConfig.uri('x').host.startsWith('127.')) {
      fail('Hanya untuk server lokal');
    }
    HttpOverrides.global = null;
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final DateTime now = DateTime.now();

    await masuk('superuji', '');
    final int cid = await SuperAdminService.tambahPerusahaan(
        code: kode, name: 'PT Contoh Maju Sejahtera');
    await SuperAdminService.tambahHrAdmin(
        companyId: cid,
        firstName: 'Sari',
        lastName: 'Dewi',
        username: 'sari',
        email: 'sari@contoh.test',
        password: sandi);

    await masuk('sari');
    final List<String> divisi = <String>['HRD & Umum', 'Keuangan', 'Operasional', 'ICT', 'Marketing'];
    for (final String n in divisi) {
      await api('divisions.php', <String, dynamic>{
        'action': 'create', 'name': n, 'nama': n, 'divisi': n, 'head_employee_id': 0,
      });
    }
    final Map<String, int> dv = <String, int>{
      for (final dynamic x in isi(await api('divisions.php')))
        '${x['name'] ?? x['nama']}': int.parse('${x['id']}'),
    };
    for (final List<String> d in <List<String>>[
      <String>['Digital', 'Marketing'], <String>['Event', 'Marketing'],
      <String>['Aplikasi', 'ICT'], <String>['Jaringan', 'ICT'],
      <String>['Gudang', 'Operasional'], <String>['Pengiriman', 'Operasional'],
      <String>['Akunting', 'Keuangan'], <String>['Perpajakan', 'Keuangan'],
      <String>['Rekrutmen', 'HRD & Umum'],
    ]) {
      final int v = dv[d[1]]!;
      await api('departments.php', <String, dynamic>{
        'action': 'create', 'name': d[0], 'nama': d[0], 'departemen': d[0],
        'department': d[0], 'division_ids': <int>[v], 'division_id': '$v',
        'primary_division_id': v,
      });
    }
    final Map<String, int> dp = <String, int>{
      for (final dynamic x in isi(await api('departments.php')))
        '${x['name']}': int.parse('${x['id']}'),
    };
    for (final String n in <String>{for (final List<String> o in orang) o[4]}) {
      await api('designations.php', <String, dynamic>{
        'action': 'create', 'name': n, 'nama': n, 'title': n, 'jabatan': n,
        'is_bod': n == 'Direktur Utama' ? 1 : 0,
      });
    }
    final Map<String, int> jb = <String, int>{
      for (final dynamic x in isi(await api('designations.php')))
        '${x['name'] ?? x['title']}': int.parse('${x['id']}'),
    };
    int ke = 10;
    for (final List<String> o in orang) {
      ke++;
      await api('tambah_karyawan.php', <String, dynamic>{
        'first_name': o[0], 'last_name': o[1],
        'gender': 'Female', 'email': '${o[0].toLowerCase()}@contoh.test',
        'mobile_no': '0812000000$ke', 'status': '1',
        'user_name': o[0].toLowerCase(), 'password': sandi,
        'divisi': o[2], 'division': o[2], 'division_id': dv[o[2]],
        'departemen': o[3], 'department': o[3], 'department_id': dp[o[3]],
        'jabatan': o[4], 'position_name': o[4], 'designation_id': jb[o[4]],
      });
    }
    final List<dynamic> ks = await KaryawanService.fetchAll();
    final Map<String, dynamic> e = <String, dynamic>{
      for (final dynamic k in ks) k.username as String: k,
    };
    for (final MapEntry<String, String> h in <String, String>{
      'Marketing': 'nadia', 'ICT': 'fajar', 'Operasional': 'budi', 'Keuangan': 'rina',
    }.entries) {
      await api('divisions.php', <String, dynamic>{
        'action': 'update', 'id': dv[h.key], 'name': h.key, 'nama': h.key,
        'divisi': h.key, 'head_employee_id': e[h.value].id,
        'ketua_employee_id': e[h.value].id,
      });
    }
    await LocationService.createLocation(
        name: 'Kantor Pusat', latitude: '-6.1754000', longitude: '106.8272000', radiusMeter: 150);
    await api('update_jam_kerja.php', <String, String>{'jam_masuk': jamMasuk, 'jam_keluar': jamPulang});
    for (final (DateTime d, String t) in <(DateTime, String)>[
      (DateTime(2026, 12, 25), 'Hari Raya Natal'), (DateTime(2027), 'Tahun Baru Masehi'),
    ]) {
      await HolidayService.add(date: d, title: t, isNational: true);
    }
    for (final dynamic k in ks) {
      for (final int y in <int>[2026]) {
        await LeaveBalanceService.addEntitlement(employeeId: k.id as int, days: 12, year: y)
            .then<void>((_) {}, onError: (Object x) => print('! kuota $x'));
      }
    }
    for (final List<String> p in <List<String>>[
      <String>['Libur Akhir Tahun', 'Kantor tutup 31 Desember sampai 1 Januari. Selamat berlibur bersama keluarga.'],
      <String>['Rapat Bulanan Divisi', 'Rapat bulanan dimulai pukul 09.00 di ruang rapat lantai 2.'],
      <String>['Pembaruan Peraturan Perusahaan', 'Peraturan perusahaan terbaru sudah dapat dibaca di aplikasi.'],
    ]) {
      await api('tambah_pengumuman.php', <String, dynamic>{
        'title': p[0], 'judul': p[0], 'message': p[1], 'isi': p[1],
        'target_mode': 'all', 'target_type': 'all', 'target_employee_ids': <int>[],
        'recipient_employee_ids': <int>[], 'allow_comments': 1, 'attachment': '', 'attachments': '[]',
      });
    }
    for (final (String j, String b, String t) in <(String, String, String)>[
      ('Slip Gaji Oktober', '10', '2026'), ('Slip Gaji November', '11', '2026'), ('Slip Gaji Desember', '12', '2026'),
    ]) {
      await form('pay_slips.php', <String, dynamic>{
        ...EmployeeRequest.paySlipCreateBody(
            employeeId: e['laras'].id as int, judul: j, bulan: b, tahun: t, catatan: ''),
        'attachment_name': '$j.pdf',
      }, 'file', nama: '$j.pdf');
    }

    // Foto memakai avatar bawaan aplikasi.
    for (final List<String> o in orang.where((List<String> o) => o[5].isNotEmpty)) {
      await masuk(o[0].toLowerCase());
      await AvatarService.upload(
          employeeId: e[o[0].toLowerCase()].id as int, username: o[0].toLowerCase(),
          bytes: Uint8List.fromList(File('assets/avatars/${o[5]}.png').readAsBytesSync()),
          filename: 'a.png', mimeType: 'image/png');
    }

    await masuk('laras');
    final int laras = e['laras'].id as int;
    final int nadiaUser = e['nadia'].userId as int;
    // Riwayat beberapa hari terakhir.
    await form('performance_management.php', EmployeeRequest.performanceCreateBody(
        employeeId: laras, atasanTujuanId: nadiaUser, periode: '2026-Q4', periodLabel: 'Kuartal 4 2026',
        judul: 'Kampanye Akhir Tahun', deskripsi: 'Hasil kampanye digital kuartal 4.', attachmentName: 'hasil.pdf'),
        'file[]');
    for (final (String j, String d) in <(String, String)>[
      ('Surat Keterangan Kerja', 'Untuk pengajuan KPR'), ('Perubahan Data Rekening', 'Ganti rekening gaji'),
    ]) {
      await HrTicketService.createAdminTicket(
          adminType: j, title: j, description: d, neededDate: tgl(now.add(const Duration(days: 7))),
          attachment: HrTicketUpload(name: 'berkas.png', mime: 'image/png',
              bytes: File('assets/logo/dignity-mark.png').readAsBytesSync()));
    }
    for (final (String rs, String dg, String rp) in <(String, String, String)>[
      ('Klinik Sehat', 'Demam', '185000'), ('RS Contoh', 'Pemeriksaan gigi', '350000'),
    ]) {
      await form('medical_claims.php', <String, dynamic>{
        'action': 'create', 'claim_date': tgl(now), 'patient_name': 'Laras Pratiwi',
        'patient_relation': 'Diri Sendiri', 'hospital_name': rs, 'diagnosis': dg, 'amount': rp,
      }, 'receipt', nama: 'kuitansi.pdf');
    }
    final dynamic g = await RoomChatService.createGroup('Tim Marketing', <int>[
      nadiaUser, e['yoga'].userId as int, e['intan'].userId as int, e['tiara'].userId as int,
    ]);
    final String gid = '${g.id}';
    for (final (String u, String m) in <(String, String)>[
      ('nadia', 'Selamat pagi tim, materi kampanye sudah siap?'),
      ('laras', 'Sudah, Bu. Tinggal cek final sore ini.'),
      ('yoga', 'Desain banner juga sudah selesai.'),
      ('nadia', 'Bagus! Laras, cutimu sudah saya setujui ya.'),
      ('laras', 'Terima kasih banyak, Bu!'),
    ]) {
      await masuk(u);
      await RoomChatService.sendMessage(gid, m);
    }
    final dynamic dr = await RoomChatService.openDirectRoom(e['dimas'].userId as int);
    await RoomChatService.sendMessage('${dr.id}', 'Mas Dimas, laptopku sudah normal lagi. Makasih!');

    // Pengajuan cuti tim lain agar layar persetujuan head terisi.
    DateTime mulai = DateTime(2026, 12, 29);
    for (final (String u, String j, int n, String k) in <(String, String, int, String)>[
      ('yoga', 'Pulang ke Solo', 2, 'Cuti Tahunan'), ('intan', 'Mengurus pindahan rumah', 1, 'Cuti Tahunan'),
    ]) {
      await masuk(u);
      await api('cuti.php', EmployeeRequest.leaveCreatePayload(
          employeeId: e[u].id as int, title: k, reason: j, startDate: tgl(mulai),
          endDate: tgl(mulai.add(Duration(days: n - 1))), leaderUserId: nadiaUser, days: n, category: k));
    }
    // Absensi masuk hari ini untuk sebagian karyawan (Laras direkam terpisah).
    int menit = 2;
    for (final List<String> o in orang.where((List<String> o) => o[0] != 'Laras').take(11)) {
      final String u = o[0].toLowerCase();
      await masuk(u);
      menit += 3;
      await api('absen.php', EmployeeRequest.absenMasuk(
          employeeId: AppSession.getEmployeeId(), userId: AppSession.getUserId(),
          latitude: -6.1752, longitude: 106.8274, tanggalLokal: tgl(now),
          waktuLokal: '08:${menit.toString().padLeft(2, '0')}:00', accuracy: 6,
          selfie: 'data:image/png;base64,${base64Encode(File('assets/avatars/${o[5].isEmpty ? '07-fajar' : o[5]}.png').readAsBytesSync())}'));
    }
    print('SELESAI ${e.map((String k, dynamic v) => MapEntry(k, v.id))}');
  }, timeout: const Timeout(Duration(minutes: 3)));
}
