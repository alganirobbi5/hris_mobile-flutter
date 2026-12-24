import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'helpers/pump.dart';
import 'package:hris_mobile/config/app_version.dart';
import 'package:hris_mobile/main.dart';
import 'package:hris_mobile/screens/absen_success_screen.dart';
import 'package:hris_mobile/screens/edit_perusahaan_screen.dart';
import 'package:hris_mobile/screens/hr_ticket_screen.dart';
import 'package:hris_mobile/screens/main_screen.dart';
import 'package:hris_mobile/screens/room_chat_screen.dart';
import 'package:hris_mobile/screens/settings_screen.dart';
import 'package:hris_mobile/services/app_session.dart';
import 'package:hris_mobile/screens/login_screen.dart';
import 'package:hris_mobile/services/company_profile.dart';
import 'package:hris_mobile/widgets/profile_logout_button.dart';
import 'package:hris_mobile/widgets/glass_bottom_nav.dart';
import 'package:hris_mobile/widgets/selfie_preview_card.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Finder logoutHr() => find.descendant(
        of: find.byType(SettingsScreen),
        matching: find.text('Logout'),
      );

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppSession.clear();
    CompanyProfile.current = const CompanyProfileData(
      name: 'PT Contoh Maju Sejahtera',
      code: 'CMJ-2026',
    );
  });

  testWidgets('Halaman login tampil sebagai halaman awal', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const HrisApp(isLoggedIn: false));

    expect(find.textContaining(RegExp(r'^Selamat (pagi|siang|sore|malam)!$')), findsOneWidget);
    expect(find.text('Kode perusahaan'), findsOneWidget);
    expect(find.text('Masuk'), findsOneWidget);
  });

  testWidgets('Login meneruskan kode perusahaan apa pun ke server', (
    WidgetTester tester,
  ) async {
    Map<String, dynamic>? terkirim;
    final http.Client client = MockClient((http.Request request) async {
      terkirim = jsonDecode(request.body) as Map<String, dynamic>;
      return http.Response(
        jsonEncode(<String, dynamic>{'success': false, 'message': 'ditolak'}),
        401,
      );
    });

    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(home: LoginScreen(httpClient: client)),
    );

    await tester.enterText(find.byType(TextFormField).at(0), 'DGN-2026');
    await tester.enterText(find.byType(TextFormField).at(1), 'razu');
    await tester.enterText(find.byType(TextFormField).at(2), 'rahasia');
    await tester.ensureVisible(find.text('Masuk'));
    await pumpHinggaTenang(tester);
    await tester.tap(find.text('Masuk'));
    await pumpHinggaTenang(tester);

    expect(
      find.text('Kode perusahaan tidak sesuai dengan data HR'),
      findsNothing,
    );
    expect(terkirim, isNotNull);
    expect(terkirim!['company_code'], 'DGN-2026');
    expect(terkirim!['username'], 'razu');
  });

  testWidgets('Navigasi tab beranda berjalan tanpa error', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'role': 'hr',
      'api_token': 'token-widget-test',
    });
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: MainScreen()));

    expect(find.text('Ambil Foto & Absen Masuk'), findsOneWidget);

    final Finder navigationBar = find.byType(GlassBottomNav);

    expect(find.text('Cuti & Izin'), findsOneWidget);
    expect(tester.widget<GlassBottomNav>(navigationBar).currentIndex, 2);

    await tester.tap(
      find.descendant(
        of: navigationBar,
        matching: find.byIcon(Icons.campaign_outlined),
      ),
    );
    await pumpHinggaTenang(tester);
    expect(find.text('SOROTAN BERITA'), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: navigationBar,
        matching: find.byIcon(Icons.person_outline_rounded),
      ),
    );
    await pumpHinggaTenang(tester);
    expect(find.text('Profile'), findsWidgets);
    expect(tester.widget<GlassBottomNav>(navigationBar).currentIndex, 4);
    expect(find.text('Perusahaan & Operasional'), findsOneWidget);

    await tester.fling(
      find.text('Perusahaan & Operasional'),
      const Offset(0, -600),
      1200,
    );
    await pumpHinggaTenang(tester);
    await tester.tap(find.text('Layanan HR, Regulasi & Laporan'));
    await pumpHinggaTenang(tester);
    await tester.tap(find.text('Laporan'));
    await pumpHinggaTenang(tester);
    expect(find.text('Laporan Absensi'), findsOneWidget);
  });

  testWidgets('Menu Persetujuan Cuti tersedia di Settings untuk role HR', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'role': 'hr',
      'api_token': 'token-widget-test',
    });

    await tester.pumpWidget(const MaterialApp(home: MainScreen()));
    await pumpHinggaTenang(tester);

    expect(find.text('Profile'), findsOneWidget);
    await tester.tap(find.text('Profile'));
    await pumpHinggaTenang(tester);
    await tester.ensureVisible(find.text('Cuti, Izin & Persetujuan'));
    await pumpHinggaTenang(tester);
    await tester.tap(find.text('Cuti, Izin & Persetujuan'));
    await pumpHinggaTenang(tester);
    expect(find.text('Persetujuan'), findsOneWidget);
  });

  testWidgets('Tab Laporan tidak tampil untuk role employee', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{'role': 'employee'});

    await tester.pumpWidget(const MaterialApp(home: MainScreen()));
    await pumpHinggaTenang(tester);

    expect(find.text('Settings'), findsNothing);
    expect(find.byIcon(Icons.settings_outlined), findsNothing);
    expect(find.text('Persetujuan'), findsNothing);
  });

  testWidgets('urutan lima tab navigasi bawah untuk akun HR', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'role': 'hr',
      'api_token': 'token-widget-test',
    });
    AppSession.role = null;

    await tester.pumpWidget(const MaterialApp(home: MainScreen()));
    await pumpHinggaTenang(tester);

    final Finder nav = find.byType(GlassBottomNav);
    final List<String> labels = tester
        .widgetList<Text>(find.descendant(of: nav, matching: find.byType(Text)))
        .map((Text widget) => widget.data ?? '')
        .toList();

    expect(labels, <String>[
      'Pengumuman',
      'Cuti & Izin',
      'Room Chat',
      'Profile',
      'Absen',
    ]);
    expect(tester.widget<GlassBottomNav>(nav).currentIndex, 2);
  });

  testWidgets('urutan lima tab navigasi bawah untuk akun karyawan', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{'role': 'employee'});
    AppSession.role = null;

    await tester.pumpWidget(const MaterialApp(home: MainScreen()));
    await pumpHinggaTenang(tester);

    final Finder nav = find.byType(GlassBottomNav);
    final List<String> labels = tester
        .widgetList<Text>(find.descendant(of: nav, matching: find.byType(Text)))
        .map((Text widget) => widget.data ?? '')
        .toList();

    expect(labels, <String>[
      'Pengumuman',
      'Cuti & Izin',
      'Room Chat',
      'Profile',
      'Absen',
    ]);
    expect(tester.widget<GlassBottomNav>(nav).currentIndex, 2);
    expect(find.text('Settings'), findsNothing);
  });

  testWidgets('tombol Absen di tengah menonjol di atas bar navigasi', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{'role': 'employee'});
    AppSession.role = null;

    await tester.pumpWidget(const MaterialApp(home: MainScreen()));
    await pumpHinggaTenang(tester);

    final Finder nav = find.byType(GlassBottomNav);
    final Finder tombolAbsen = find.descendant(
      of: nav,
      matching: find.byWidgetPredicate(
        (Widget widget) =>
            widget is Semantics &&
            widget.properties.button == true &&
            widget.properties.label == 'Absen',
      ),
    );

    expect(tombolAbsen, findsOneWidget);
    final double atasBar = tester.getTopLeft(
      find.descendant(of: nav, matching: find.byType(BackdropFilter)),
    ).dy;
    expect(tester.getTopLeft(tombolAbsen).dy, lessThan(atasBar));

    await tester.tap(tombolAbsen);
    await pumpHinggaTenang(tester);
    expect(tester.widget<GlassBottomNav>(nav).currentIndex, 2);
    expect(find.text('Ambil Foto & Absen Masuk'), findsOneWidget);
  });

  testWidgets('tab Room Chat dapat dibuka oleh karyawan dan HR', (
    WidgetTester tester,
  ) async {
    for (final String role in <String>['employee', 'hr']) {
      SharedPreferences.setMockInitialValues(<String, Object>{'role': role});
      AppSession.role = null;
      await tester.pumpWidget(const MaterialApp(home: MainScreen()));
      await pumpHinggaTenang(tester);

      await tester.tap(
        find.descendant(
          of: find.byType(GlassBottomNav),
          matching: find.text('Room Chat'),
        ),
      );
      await pumpHinggaTenang(tester);

      expect(find.byType(RoomChatScreen), findsOneWidget);
    }
  });

  testWidgets('Menu Utama karyawan membuka Tiket HR', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{'role': 'employee'});
    AppSession.role = null;

    await tester.pumpWidget(const MaterialApp(home: MainScreen()));
    await pumpHinggaTenang(tester);

    expect(find.text('Menu Utama'), findsOneWidget);

    await tester.ensureVisible(find.text('Tiket HR'));
    await tester.pump();
    await tester.tap(find.text('Tiket HR'));
    await tester.pump();
    await tester.pump();
    expect(find.byType(HrTicketScreen), findsOneWidget);
  });

  testWidgets('tombol Ambil Absen terlihat tanpa scroll di layar HP standar', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues(<String, Object>{'role': 'employee'});
    AppSession.role = null;

    await tester.pumpWidget(const MaterialApp(home: MainScreen()));
    await pumpHinggaTenang(tester);

    final Finder tombol = find.text('Ambil Foto & Absen Masuk');
    expect(tombol, findsOneWidget);

    final double bawahTombol = tester.getBottomLeft(tombol).dy;
    expect(bawahTombol, lessThan(tester.getTopLeft(find.byType(GlassBottomNav)).dy));
    expect(bawahTombol, lessThan(740));
    expect(
      tester.getTopLeft(find.textContaining('Karyawan!')).dy,
      lessThan(tester.getTopLeft(find.byType(SelfiePreviewCard)).dy),
    );
    expect(
      tester.getTopLeft(tombol).dy,
      lessThan(tester.getTopLeft(find.byType(SelfiePreviewCard)).dy),
    );
  });

  testWidgets('Halaman Profil bisa dibuka oleh role employee', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'role': 'employee',
      'user_id': 2,
      'employee_id': 2,
    });

    await tester.pumpWidget(const MaterialApp(home: MainScreen()));
    await pumpHinggaTenang(tester);

    expect(find.text('Cuti & Izin'), findsWidgets);
    expect(find.text('Ambil Foto & Absen Masuk'), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byType(GlassBottomNav),
        matching: find.text('Profile'),
      ),
    );
    await pumpHinggaTenang(tester);
    await tester.scrollUntilVisible(
      find.byType(ProfileLogoutButton),
      600,
      scrollable: find.byType(Scrollable).last,
    );
    await pumpHinggaTenang(tester);

    expect(find.text('Logout'), findsWidgets);
    expect(find.text(AppVersion.label), findsWidgets);

    await tester.scrollUntilVisible(
      find.byTooltip('Edit profil'),
      -600,
      scrollable: find.byType(Scrollable).last,
    );
    await pumpHinggaTenang(tester);
    await tester.tap(find.byTooltip('Edit profil'));
    await pumpHinggaTenang(tester);

    expect(find.text('Profil'), findsWidgets);
    expect(find.text('Logout'), findsNothing);
    expect(find.text(AppVersion.label), findsNothing);
    expect(find.text('Edit Profil Perusahaan'), findsNothing);
  });

  testWidgets('Profil dan logout tersedia untuk Admin HR tanpa employee_id', (
    WidgetTester tester,
  ) async {
    await AppSession.clear();
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString('role', 'hr');
    await prefs.setInt('user_id', 1);
    await prefs.setString('username', 'admin');
    await prefs.setString('nama_lengkap', 'Admin HR');
    await prefs.setString('company_name', 'PT Dignity');
    await prefs.setString('company_code', 'DGN-2026');

    await tester.pumpWidget(const MaterialApp(home: MainScreen()));
    await pumpHinggaTenang(tester);

    expect(find.text('Ambil Foto & Absen Masuk'), findsOneWidget);
    expect(find.text('Pengumuman'), findsWidgets);
    expect(find.text('Profile'), findsWidgets);

    await tester.tap(
      find.descendant(
        of: find.byType(GlassBottomNav),
        matching: find.text('Profile'),
      ),
    );
    await pumpHinggaTenang(tester);
    await tester.scrollUntilVisible(
      logoutHr(),
      600,
      scrollable: find.byType(Scrollable).last,
    );
    await pumpHinggaTenang(tester);

    expect(logoutHr(), findsOneWidget);
    expect(find.text(AppVersion.label), findsWidgets);

    await tester.scrollUntilVisible(
      find.byTooltip('Edit profil'),
      -600,
      scrollable: find.byType(Scrollable).last,
    );
    await pumpHinggaTenang(tester);
    await tester.tap(find.byTooltip('Edit profil'));
    await pumpHinggaTenang(tester);

    expect(find.text('Memuat profil...'), findsNothing);
    expect(find.text('Admin HR'), findsWidgets);
    expect(find.text('admin'), findsWidgets);
    expect(find.text('HRD'), findsWidgets);
    expect(find.text('Email'), findsOneWidget);
    expect(find.text('Nama Perusahaan'), findsNothing);
    expect(find.text('Kode Perusahaan'), findsNothing);
    expect(find.text('Sisa Kuota Cuti'), findsNothing);
    expect(find.text('Jabatan'), findsNothing);
    expect(find.text('Logout'), findsNothing);
  });

  testWidgets('HR dapat membuka form edit profil perusahaan', (
    WidgetTester tester,
  ) async {
    await AppSession.clear();
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString('role', 'hr');
    await prefs.setInt('user_id', 1);
    await prefs.setString('username', 'admin');

    await tester.pumpWidget(const MaterialApp(home: MainScreen()));
    await pumpHinggaTenang(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(GlassBottomNav),
        matching: find.text('Profile'),
      ),
    );
    await pumpHinggaTenang(tester);

    await tester.tap(find.text('Perusahaan & Operasional'));
    await pumpHinggaTenang(tester);
    await tester.tap(find.text('Edit Perusahaan'));
    await pumpHinggaTenang(tester);

    expect(find.byType(EditPerusahaanScreen), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('NAMA PERUSAHAAN'), findsWidgets);
    expect(find.text('KODE PERUSAHAAN'), findsWidgets);
    expect(find.text('LOGO PERUSAHAAN'), findsOneWidget);
    expect(find.text('Simpan Perubahan'), findsOneWidget);
  });

  testWidgets('Logout Admin HR membersihkan sesi tanpa API profil', (
    WidgetTester tester,
  ) async {
    await AppSession.clear();
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString('role', 'hr');
    await prefs.setInt('user_id', 1);
    await prefs.setString('username', 'admin');
    await prefs.setString('nama_lengkap', 'Admin HR');

    await tester.pumpWidget(const MaterialApp(home: MainScreen()));
    await pumpHinggaTenang(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(GlassBottomNav),
        matching: find.text('Profile'),
      ),
    );
    await pumpHinggaTenang(tester);

    await tester.scrollUntilVisible(
      logoutHr(),
      600,
      scrollable: find.byType(Scrollable).last,
    );
    await pumpHinggaTenang(tester);
    await tester.tap(logoutHr());
    await pumpHinggaTenang(tester);
    await tester.tap(find.text('Ya'));
    await pumpHinggaTenang(tester);

    expect(find.textContaining(RegExp(r'^Selamat (pagi|siang|sore|malam)!$')), findsOneWidget);
    expect(AppSession.getRole(), isNull);
    expect(AppSession.getToken(), isNull);
    expect((await SharedPreferences.getInstance()).containsKey('user_id'),
        isFalse);
  });

  testWidgets('Halaman sukses absen menampilkan foto dan koordinat GPS', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: AbsenSuccessScreen(
          photoPath: 'foto-tidak-ada.jpg',
          latitude: -6.123456,
          longitude: 106.654321,
          takenAt: DateTime(2026, 11, 11, 8, 2, 17),
          jamMasuk: '08:02:17 WIB',
        ),
      ),
    );

    expect(find.text('Absen Berhasil'), findsOneWidget);
    expect(find.text('Rabu, 11 November 2026'), findsOneWidget);
    expect(find.text('08:02:17 WIB'), findsOneWidget);
    expect(find.text('-6.123456, 106.654321'), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
  });
}
