import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'helpers/pump.dart';
import 'package:hris_mobile/screens/kelola_hr_admin_screen.dart';
import 'package:hris_mobile/screens/kelola_perusahaan_screen.dart';
import 'package:hris_mobile/screens/main_screen.dart';
import 'package:hris_mobile/screens/settings_screen.dart';
import 'package:hris_mobile/services/app_session.dart';
import 'package:hris_mobile/services/location_service.dart';
import 'package:hris_mobile/widgets/glass_bottom_nav.dart';
import 'package:hris_mobile/widgets/profile_avatar_button.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppSession.clear();
    AppSession.token = 'token-super-admin';
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString('role', 'super_admin');
    AppSession.role = null;
  });

  test('AppSession menyimpan data perusahaan dan mendeteksi super admin', () async {
    await AppSession.setFromLogin(<String, dynamic>{
      'data': <String, dynamic>{
        'token': 'token-super',
        'company_id': 3,
        'company_code': 'SUPER',
        'company_name': 'Super Admin',
        'user': <String, dynamic>{
          'user_id': 1,
          'username': 'superadmin',
          'role': 'super_admin',
        },
      },
    });

    expect(AppSession.isSuperAdmin, isTrue);
    expect(AppSession.getCompanyId(), 3);
    expect(AppSession.getCompanyCode(), 'SUPER');
    expect(AppSession.getCompanyName(), 'Super Admin');

    final SharedPreferences prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt(AppSession.companyIdPrefKey), 3);
    expect(prefs.getString(AppSession.companyCodePrefKey), 'SUPER');
    expect(prefs.getString(AppSession.companyNamePrefKey), 'Super Admin');

    AppSession.companyId = null;
    AppSession.companyCode = null;
    AppSession.companyName = null;
    await AppSession.restore(prefs);
    expect(AppSession.getCompanyCode(), 'SUPER');

    await AppSession.clear();
    expect(AppSession.isSuperAdmin, isFalse);
    expect(AppSession.getCompanyId(), isNull);
  });

  testWidgets('super admin hanya melihat tab Pengumuman dan Settings', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: MainScreen()));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();

    final List<String> labels = tester
        .widgetList<Text>(
          find.descendant(
            of: find.byType(GlassBottomNav),
            matching: find.byType(Text),
          ),
        )
        .map((Text widget) => widget.data ?? '')
        .toList();

    expect(labels, <String>['Pengumuman', 'Profile']);
    expect(find.text('Absen'), findsNothing);
    expect(find.text('Cuti & Izin'), findsNothing);

    await tester.tap(
      find.descendant(
        of: find.byType(GlassBottomNav),
        matching: find.text('Profile'),
      ),
    );
    await pumpHinggaTenang(tester);
    expect(find.byType(ProfileAvatarButton), findsOneWidget);
  });

  testWidgets('Settings super admin menampilkan menu kelola', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: SettingsScreen(isHr: false, canApprove: false, isSuperAdmin: true),
      ),
    );
    await pumpHinggaTenang(tester);

    expect(find.text('MENU SUPER ADMIN'), findsOneWidget);
    expect(find.text('Kelola Perusahaan'), findsOneWidget);
    expect(find.text('Kelola HR / Admin'), findsOneWidget);
    expect(find.text('Tambah Karyawan'), findsNothing);
    expect(find.text('Persetujuan'), findsNothing);
    expect(find.text('Dokumen Pribadi'), findsNothing);
  });

  testWidgets('Kelola Perusahaan menampilkan daftar dan menyimpan data', (
    WidgetTester tester,
  ) async {
    final List<Map<String, dynamic>> terkirim = <Map<String, dynamic>>[];
    final http.Client client = _client(terkirim: terkirim);
    await tester.pumpWidget(
      MaterialApp(home: KelolaPerusahaanScreen(httpClient: client)),
    );
    await pumpHinggaTenang(tester);

    expect(find.text('CMJ • Contoh Maju'), findsOneWidget);
    expect(find.text('Aktif'), findsOneWidget);
    expect(find.text('Nonaktif'), findsOneWidget);

    await tester.tap(find.text('Tambah Perusahaan'));
    await pumpHinggaTenang(tester);
    await tester.enterText(find.byType(TextFormField).at(0), 'BAR-2026');
    await tester.enterText(find.byType(TextFormField).at(1), 'Perusahaan Baru');
    await tester.tap(find.text('Simpan'));
    await tester.pump();
    await tester.pump();

    expect(terkirim, hasLength(1));
    expect(terkirim.single, <String, dynamic>{
      'company_code': 'BAR-2026',
      'company_name': 'Perusahaan Baru',
    });
  });

  testWidgets('kode perusahaan invalid ditolak', (WidgetTester tester) async {
    final http.Client client = _client(terkirim: <Map<String, dynamic>>[]);
    await tester.pumpWidget(
      MaterialApp(home: KelolaPerusahaanScreen(httpClient: client)),
    );
    await pumpHinggaTenang(tester);

    await tester.tap(find.text('Tambah Perusahaan'));
    await pumpHinggaTenang(tester);
    await tester.enterText(find.byType(TextFormField).at(0), 'BARU');
    await tester.enterText(find.byType(TextFormField).at(1), 'Perusahaan Baru');
    await tester.tap(find.text('Simpan'));
    await pumpHinggaTenang(tester);

    expect(
      find.text('Kode harus 8 karakter dengan format CMJ-2026 (3 huruf, "-", 4 angka)'),
      findsOneWidget,
    );
  });

  testWidgets('Kelola HR / Admin menampilkan daftar dan menyimpan data', (
    WidgetTester tester,
  ) async {
    final List<Map<String, dynamic>> terkirim = <Map<String, dynamic>>[];
    final http.Client client = _client(terkirim: terkirim);
    await tester.pumpWidget(
      MaterialApp(home: KelolaHrAdminScreen(httpClient: client)),
    );
    await pumpHinggaTenang(tester);

    expect(find.text('Andi Admin'), findsOneWidget);
    expect(find.text('andi • andi@example.com • CMJ • Aktif'), findsOneWidget);

    await tester.tap(find.text('Tambah HR / Admin'));
    await pumpHinggaTenang(tester);

    await tester.tap(find.byType(DropdownButtonFormField<int>));
    await pumpHinggaTenang(tester);
    await tester.tap(find.text('CMJ • Contoh Maju').last);
    await pumpHinggaTenang(tester);

    await tester.enterText(find.byType(TextFormField).at(0), 'Budi');
    await tester.enterText(find.byType(TextFormField).at(1), 'HR');
    await tester.enterText(find.byType(TextFormField).at(2), 'budi.hr');
    await tester.enterText(find.byType(TextFormField).at(3), 'budi@example.com');
    await tester.enterText(find.byType(TextFormField).at(4), 'rahasia');
    await tester.tap(find.text('Simpan'));
    await tester.pump();
    await tester.pump();

    expect(terkirim, hasLength(1));
    expect(terkirim.single, <String, dynamic>{
      'company_id': 1,
      'first_name': 'Budi',
      'last_name': 'HR',
      'username': 'budi.hr',
      'email': 'budi@example.com',
      'password': 'rahasia',
    });
  });

  testWidgets('super admin dapat menghapus perusahaan', (
    WidgetTester tester,
  ) async {
    final List<Map<String, dynamic>> terkirim = <Map<String, dynamic>>[];
    final http.Client client = _client(terkirim: terkirim);
    await tester.pumpWidget(
      MaterialApp(home: KelolaPerusahaanScreen(httpClient: client)),
    );
    await pumpHinggaTenang(tester);

    expect(find.byTooltip('Hapus perusahaan'), findsNWidgets(2));

    await tester.tap(find.byTooltip('Hapus perusahaan').first);
    await pumpHinggaTenang(tester);
    await tester.tap(find.text('Hapus'));
    await tester.pump();
    await tester.pump();

    expect(terkirim, hasLength(1));
    expect(terkirim.single, <String, dynamic>{
      'action': 'delete',
      'id': 1,
    });
  });

  testWidgets('super admin dapat menghapus akun HR/Admin', (
    WidgetTester tester,
  ) async {
    final List<Map<String, dynamic>> terkirim = <Map<String, dynamic>>[];
    final http.Client client = _client(terkirim: terkirim);
    await tester.pumpWidget(
      MaterialApp(home: KelolaHrAdminScreen(httpClient: client)),
    );
    await pumpHinggaTenang(tester);

    expect(find.byTooltip('Hapus akun HR/Admin'), findsOneWidget);
    await tester.tap(find.byTooltip('Hapus akun HR/Admin'));
    await pumpHinggaTenang(tester);
    await tester.tap(find.text('Hapus'));
    await tester.pump();
    await tester.pump();

    expect(terkirim, hasLength(1));
    expect(terkirim.single, <String, dynamic>{
      'action': 'delete',
      'id': 5,
    });
  });

  test('LocationService meneruskan company_id ke API lokasi', () async {
    final List<Uri> gets = <Uri>[];
    final List<Map<String, dynamic>> posts = <Map<String, dynamic>>[];
    final http.Client client = MockClient((http.Request request) async {
      final String path = request.url.path;
      if (request.method == 'GET' && path.endsWith('/locations.php')) {
        gets.add(request.url);
        return http.Response(
          jsonEncode(<String, dynamic>{
            'success': true,
            'locations': <dynamic>[],
          }),
          200,
        );
      }
      if (path.endsWith('/tambah_lokasi.php') ||
          path.endsWith('/locations.php')) {
        posts.add(jsonDecode(request.body) as Map<String, dynamic>);
        return http.Response(
          jsonEncode(<String, dynamic>{'success': true}),
          200,
        );
      }
      return http.Response('', 404);
    });

    await LocationService.getLocations(companyId: 11, client: client);
    await LocationService.createLocation(
      name: 'Kantor Pusat',
      latitude: '-6.2',
      longitude: '106.8',
      radiusMeter: 100,
      companyId: 11,
      client: client,
    );
    await LocationService.deleteLocation(5, companyId: 11, client: client);

    expect(gets.single.queryParameters['company_id'], '11');
    expect(posts.first['company_id'], 11);
    expect(posts.first['nama_lokasi'], 'Kantor Pusat');
    expect(posts.last, <String, dynamic>{
      'action': 'delete',
      'id': 5,
      'company_id': 11,
    });
  });

  testWidgets('Settings HR menaruh Ubah Lokasi setelah Edit Perusahaan', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: SettingsScreen(isHr: true, canApprove: false)),
    );
    await pumpHinggaTenang(tester);

    await tester.tap(find.text('Perusahaan & Operasional'));
    await pumpHinggaTenang(tester);

    final double edit = tester.getCenter(find.text('Edit Perusahaan')).dy;
    final double lokasi = tester.getCenter(find.text('Ubah Lokasi')).dy;
    final double jam =
        tester.getCenter(find.text('Regulasi Hari & Jam Kerja')).dy;
    expect(lokasi, greaterThan(edit));
    expect(lokasi, lessThan(jam));
  });

  testWidgets('Tambah perusahaan menyimpan lokasi untuk company_id baru', (
    WidgetTester tester,
  ) async {
    _layarTinggi(tester);
    final List<Map<String, dynamic>> lokasiPosts = <Map<String, dynamic>>[];
    final http.Client client = MockClient((http.Request request) async {
      final String path = request.url.path;
      if (path.endsWith('/companies.php')) {
        if (request.method == 'POST') {
          return http.Response(
            jsonEncode(<String, dynamic>{'success': true, 'id': 11}),
            201,
          );
        }
        return http.Response(
          jsonEncode(<String, dynamic>{
            'success': true,
            'companies': <dynamic>[],
          }),
          200,
        );
      }
      if (path.endsWith('/tambah_lokasi.php')) {
        lokasiPosts.add(jsonDecode(request.body) as Map<String, dynamic>);
        return http.Response(
          jsonEncode(<String, dynamic>{'success': true}),
          200,
        );
      }
      return http.Response('', 404);
    });

    await tester.pumpWidget(
      MaterialApp(home: KelolaPerusahaanScreen(httpClient: client)),
    );
    await pumpHinggaTenang(tester);

    await tester.tap(find.text('Tambah Perusahaan'));
    await pumpHinggaTenang(tester);
    await tester.enterText(find.byType(TextFormField).at(0), 'BAR-2026');
    await tester.enterText(find.byType(TextFormField).at(1), 'Perusahaan Baru');

    await tester.tap(find.text('Tambah Lokasi'));
    await pumpHinggaTenang(tester);
    await tester.enterText(_dialogField(tester, 0), 'Kantor Cabang');
    await tester.enterText(_dialogField(tester, 1), '-6.200000');
    await tester.enterText(_dialogField(tester, 2), '106.816666');
    await tester.enterText(_dialogField(tester, 3), '150');
    await tester.tap(find.text('Simpan Lokasi'));
    await pumpHinggaTenang(tester);
    expect(find.text('Kantor Cabang'), findsOneWidget);

    await tester.ensureVisible(find.text('Simpan'));
    await tester.tap(find.text('Simpan'));
    await pumpHinggaTenang(tester);

    expect(lokasiPosts, hasLength(1));
    expect(lokasiPosts.single, <String, dynamic>{
      'nama_lokasi': 'Kantor Cabang',
      'latitude': '-6.200000',
      'longitude': '106.816666',
      'radius_meter': 150,
      'company_id': 11,
    });
  });

  testWidgets('Edit perusahaan memuat dan mengelola lokasi kantor', (
    WidgetTester tester,
  ) async {
    _layarTinggi(tester);
    final List<Map<String, dynamic>> lokasiPosts = <Map<String, dynamic>>[];
    final http.Client client = MockClient((http.Request request) async {
      final String path = request.url.path;
      if (path.endsWith('/companies.php')) {
        return http.Response(
          jsonEncode(<String, dynamic>{
            'success': true,
            'companies': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 11,
                'company_code': 'CMJ-2026',
                'company_name': 'Contoh Maju',
                'status': 1,
              },
            ],
          }),
          200,
        );
      }
      if (request.method == 'GET' && path.endsWith('/locations.php')) {
        expect(request.url.queryParameters['company_id'], '11');
        return http.Response(
          jsonEncode(<String, dynamic>{
            'success': true,
            'locations': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 5,
                'nama_lokasi': 'Kantor Pusat',
                'latitude': '-6.2',
                'longitude': '106.8',
                'radius_meter': 100,
              },
            ],
          }),
          200,
        );
      }
      if (path.endsWith('/tambah_lokasi.php') ||
          path.endsWith('/locations.php')) {
        lokasiPosts.add(jsonDecode(request.body) as Map<String, dynamic>);
        return http.Response(
          jsonEncode(<String, dynamic>{'success': true}),
          200,
        );
      }
      return http.Response('', 404);
    });

    await tester.pumpWidget(
      MaterialApp(home: KelolaPerusahaanScreen(httpClient: client)),
    );
    await pumpHinggaTenang(tester);

    await tester.tap(find.byTooltip('Edit perusahaan'));
    await pumpHinggaTenang(tester);
    expect(find.text('Kantor Pusat'), findsOneWidget);
    expect(find.text('-6.2, 106.8 • 100 m'), findsOneWidget);

    await tester.tap(find.text('Tambah Lokasi'));
    await pumpHinggaTenang(tester);
    await tester.enterText(_dialogField(tester, 0), 'Kantor Baru');
    await tester.enterText(_dialogField(tester, 1), '-6.3');
    await tester.enterText(_dialogField(tester, 2), '106.9');
    await tester.tap(find.text('Simpan Lokasi'));
    await pumpHinggaTenang(tester);

    expect(lokasiPosts.first['company_id'], 11);
    expect(lokasiPosts.first['nama_lokasi'], 'Kantor Baru');

    await tester.tap(find.byTooltip('Hapus lokasi'));
    await pumpHinggaTenang(tester);
    expect(lokasiPosts.last, <String, dynamic>{
      'action': 'delete',
      'id': 5,
      'company_id': 11,
    });
  });
}

Finder _dialogField(WidgetTester tester, int index) {
  final Finder dialog = find
      .ancestor(
        of: find.text('Simpan Lokasi'),
        matching: find.byType(AlertDialog),
      )
      .first;
  return find
      .descendant(of: dialog, matching: find.byType(TextFormField))
      .at(index);
}

void _layarTinggi(WidgetTester tester) {
  tester.view.physicalSize = const Size(900, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

http.Client _client({required List<Map<String, dynamic>> terkirim}) {
  return MockClient((http.Request request) async {
    final String path = request.url.path;
    if (path.endsWith('/companies.php')) {
      if (request.method == 'DELETE') {
        terkirim.add(jsonDecode(request.body) as Map<String, dynamic>);
        return http.Response(
          jsonEncode(<String, dynamic>{'success': true}),
          200,
        );
      }
      if (request.method == 'POST') {
        terkirim.add(jsonDecode(request.body) as Map<String, dynamic>);
        return http.Response(
          jsonEncode(<String, dynamic>{'success': true}),
          201,
        );
      }
      return http.Response(
        jsonEncode(<String, dynamic>{
          'success': true,
          'companies': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 1,
              'company_code': 'CMJ',
              'company_name': 'Contoh Maju',
              'address': 'Jl. Contoh',
              'status': 1,
            },
            <String, dynamic>{
              'id': 2,
              'company_code': 'ABC',
              'company_name': 'Alpha Beta',
              'status': 0,
            },
          ],
        }),
        200,
      );
    }
    if (path.endsWith('/super_admin_hr.php')) {
      if (request.method == 'DELETE') {
        terkirim.add(jsonDecode(request.body) as Map<String, dynamic>);
        return http.Response(
          jsonEncode(<String, dynamic>{'success': true}),
          200,
        );
      }
      if (request.method == 'POST') {
        terkirim.add(jsonDecode(request.body) as Map<String, dynamic>);
        return http.Response(
          jsonEncode(<String, dynamic>{'success': true}),
          201,
        );
      }
      return http.Response(
        jsonEncode(<String, dynamic>{
          'success': true,
          'hr': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 5,
              'first_name': 'Andi',
              'last_name': 'Admin',
              'username': 'andi',
              'email': 'andi@example.com',
              'company_name': 'CMJ',
            },
          ],
        }),
        200,
      );
    }
    return http.Response('', 404);
  });
}
