import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'helpers/pump.dart';
import 'package:hris_mobile/screens/kontak_karyawan_screen.dart';
import 'package:hris_mobile/screens/settings_screen.dart';
import 'package:hris_mobile/services/app_session.dart';
import 'package:hris_mobile/services/karyawan_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppSession.clear();
  });

  test('KaryawanItem membaca role/jabatan dari backend', () {
    final KaryawanItem item = KaryawanItem.fromJson(<String, dynamic>{
      'id': 1,
      'username': 'andi.hr',
      'nama_lengkap': 'Andi Pratama',
      'email': 'andi@example.com',
      'mobile_no': '08123456789',
      'designation_name': 'Staff HR',
    });
    expect(item.role, 'Staff HR');
    expect(item.namaLengkap, 'Andi Pratama');
  });

  test('label role dinormalisasi tanpa TEACHER', () {
    KaryawanItem item({
      String role = '',
      bool isLeader = false,
    }) =>
        KaryawanItem(
          id: 1,
          username: 'karyawan',
          namaLengkap: 'Karyawan',
          email: '',
          mobileNo: '',
          statusAktif: true,
          role: role,
          isLeader: isLeader,
        );

    expect(item(role: 'leader').roleLabel, 'Head/Atasan Divisi');
    expect(item(role: 'employee', isLeader: true).roleLabel, 'Head/Atasan Divisi');
    expect(item(role: 'hr').roleLabel, 'HR');
    expect(item(role: 'admin').roleLabel, 'HR');
    expect(item(role: 'super_admin').roleLabel, 'SUPER ADMIN');
    expect(item(role: 'employee').roleLabel, 'EMPLOYEE');
    expect(item(role: 'teacher').roleLabel, 'EMPLOYEE');
    expect(item().roleLabel, 'EMPLOYEE');

    final KaryawanItem dariJson = KaryawanItem.fromJson(<String, dynamic>{
      'id': 9,
      'username': 'pimpinan',
      'nama_lengkap': 'Pimpinan',
      'is_leader': true,
    });
    expect(dariJson.roleLabel, 'Head/Atasan Divisi');
  });

  testWidgets('Settings HR menampilkan menu Hubungi Karyawan', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: SettingsScreen(isHr: true, canApprove: false)),
    );
    await pumpHinggaTenang(tester);

    await tester.tap(find.text('Manajemen Karyawan'));
    await pumpHinggaTenang(tester);

    expect(find.text('Hubungi Karyawan'), findsOneWidget);
    expect(find.text('Update Karyawan'), findsOneWidget);
  });

  testWidgets('Kartu karyawan menampilkan kontak dan Chat WhatsApp', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(900, 3600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString('company_name', 'PT Contoh');
    await prefs.setString('company_code', 'CMJ-2026');

    final http.Client client = MockClient((http.Request request) async {
      if (request.url.path.endsWith('/employees.php')) {
        return http.Response(
          jsonEncode(<String, dynamic>{
            'success': true,
            'data': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 1,
                'username': 'andi.hr',
                'nama_lengkap': 'Andi Pratama',
                'email': 'andi@example.com',
                'mobile_no': '08123456789',
                'role': 'leader',
                'status': '1',
              },
              <String, dynamic>{
                'id': 2,
                'username': 'budi.s',
                'nama_lengkap': 'Budi Santoso',
                'email': 'budi@example.com',
                'mobile_no': '',
                'role': 'teacher',
                'status': '1',
              },
              <String, dynamic>{
                'id': 3,
                'username': 'siti.hr',
                'nama_lengkap': 'Siti Rahmawati',
                'email': 'siti@example.com',
                'mobile_no': '62812345670',
                'role': 'hr',
                'status': '1',
              },
              <String, dynamic>{
                'id': 4,
                'username': 'rudi.l',
                'nama_lengkap': 'Rudi Hartono',
                'email': 'rudi@example.com',
                'mobile_no': '08123456771',
                'role': 'employee',
                'is_leader': true,
                'status': '1',
              },
            ],
          }),
          200,
        );
      }
      return http.Response('', 404);
    });

    await tester.pumpWidget(
      MaterialApp(home: KontakKaryawanScreen(httpClient: client)),
    );
    await pumpHinggaTenang(tester);

    expect(find.text('PT Contoh'), findsNothing);
    // Kontak langsung terlihat pada kartu sederhana.
    expect(find.text('@andi.hr'), findsOneWidget);
    expect(find.text('08123456789'), findsOneWidget);
    expect(find.byTooltip('Chat WhatsApp'), findsNWidgets(3));

    expect(find.text('Head/Atasan Divisi'), findsNWidgets(2));
    expect(find.text('HR'), findsOneWidget);
    expect(find.text('EMPLOYEE'), findsOneWidget);
    expect(find.text('TEACHER'), findsNothing);

    final Finder kolomCari = find.byWidgetPredicate(
      (Widget widget) =>
          widget is TextField &&
          widget.decoration?.hintText ==
              'Cari nama, username, atau No. HP karyawan...',
    );
    expect(kolomCari, findsOneWidget);

    await tester.enterText(kolomCari, '08123456789');
    await pumpHinggaTenang(tester);
    expect(find.text('Andi Pratama'), findsOneWidget);
    expect(find.text('Budi Santoso'), findsNothing);

    await tester.tap(find.byTooltip('Bersihkan pencarian'));
    await pumpHinggaTenang(tester);
    await tester.enterText(kolomCari, 'budi');
    await pumpHinggaTenang(tester);
    expect(find.text('Budi Santoso'), findsOneWidget);
    expect(find.text('Andi Pratama'), findsNothing);
  });

  test('fetchAll memakai kontak_karyawan.php saat employees.php gagal', () async {
    final List<String> dipanggil = <String>[];
    final http.Client client = MockClient((http.Request request) async {
      dipanggil.add(request.url.pathSegments.last);
      if (request.url.path.endsWith('/employees.php')) {
        return http.Response('{"success":false}', 500);
      }
      return http.Response(
        jsonEncode(<String, dynamic>{
          'success': true,
          'data': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 8,
              'user_name': 'muji.sapari',
              'full_name': 'Muji Sapari',
              'phone': '08123456789',
              'division_name': 'Operasional',
              'department_name': 'Lapangan',
              'is_leader': 0,
            },
          ],
        }),
        200,
      );
    });

    final List<KaryawanItem> hasil =
        await KaryawanService.fetchAll(client: client);

    expect(dipanggil, <String>['employees.php', 'kontak_karyawan.php']);
    expect(hasil, hasLength(1));
    expect(hasil.first.namaLengkap, 'Muji Sapari');
    expect(hasil.first.mobileNo, '08123456789');
    expect(hasil.first.divisi, 'Operasional');
  });

  testWidgets('Hubungi Karyawan tampil saat endpoint utama gagal', (
    WidgetTester tester,
  ) async {
    final http.Client client = MockClient((http.Request request) async {
      if (request.url.path.endsWith('/employees.php')) {
        return http.Response('{"success":false}', 500);
      }
      return http.Response(
        jsonEncode(<String, dynamic>{
          'success': true,
          'data': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 9,
              'user_name': 'rina.w',
              'full_name': 'Rina Wulandari',
              'phone': '08129876543',
              'is_leader': 0,
            },
          ],
        }),
        200,
      );
    });

    await tester.pumpWidget(
      MaterialApp(home: KontakKaryawanScreen(httpClient: client)),
    );
    await pumpHinggaTenang(tester);

    expect(find.text('Gagal memuat daftar karyawan.'), findsNothing);
    expect(find.text('Rina Wulandari'), findsOneWidget);
    expect(find.text('08129876543'), findsOneWidget);
  });
}
