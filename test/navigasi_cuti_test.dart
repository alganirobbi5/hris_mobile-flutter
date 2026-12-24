import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'helpers/pump.dart';
import 'package:hris_mobile/screens/layanan_cuti_screen.dart';
import 'package:hris_mobile/screens/main_screen.dart';
import 'package:hris_mobile/screens/menu_lainnya_screen.dart';
import 'package:hris_mobile/screens/riwayat_cuti_izin_semua_screen.dart';
import 'package:hris_mobile/screens/settings_screen.dart';
import 'package:hris_mobile/services/app_session.dart';
import 'package:hris_mobile/services/holidays_service.dart';
import 'package:hris_mobile/services/izin_keluar_service.dart';
import 'package:hris_mobile/services/kuota_cuti_log_service.dart';
import 'package:hris_mobile/services/leave_balance.dart';
import 'package:hris_mobile/services/riwayat_cuti_service.dart';
import 'package:hris_mobile/widgets/glass_bottom_nav.dart';
import 'package:hris_mobile/widgets/status_badge.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppSession.clear();
  });

  testWidgets('navigasi bawah menampilkan lima menu dengan Absen di tengah', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: MainScreen()));
    await tester.pump(const Duration(milliseconds: 200));

    final Finder nav = find.byType(GlassBottomNav);
    expect(nav, findsOneWidget);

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
  });

  testWidgets('halaman Cuti & Izin menyusunleader, libur, log, username, tombol, lalu riwayat', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(800, 4000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues(<String, Object>{'username': 'andi'});
    AppSession.username = 'andi';

    await tester.pumpWidget(
      MaterialApp(
        home: LayananCutiScreen(
          httpClient: _statusClient(),
          cutiLoader: () async => const <RiwayatCutiItem>[],
          izinLoader: () async => const <IzinKeluarItem>[],
          holidayLoader: () async => const <HolidayItem>[],
          logLoader: () async => const <KuotaCutiLogItem>[],
          quotaLoader: () async => const MyLeaveQuota(
            remainingDays: 12,
            username: 'andi',
          ),
        ),
      ),
    );
    await pumpHinggaTenang(tester);

    expect(find.text('Head/Atasan Divisi Pemberi Izin Cuti'), findsOneWidget);
    expect(find.text('Hari Libur Terdekat'), findsOneWidget);
    expect(find.text('Log Perubahan Kuota Cuti'), findsOneWidget);
    expect(find.text('andi'), findsOneWidget);
    expect(find.text('Pengajuan Cuti'), findsOneWidget);
    expect(find.text('Izin Keluar'), findsWidgets);
    expect(find.text('Riwayat Cuti & Izin Keluar'), findsOneWidget);

    final double leaderY = _y(tester, 'Head/Atasan Divisi Pemberi Izin Cuti');
    final double liburY = _y(tester, 'Hari Libur Terdekat');
    final double logY = _y(tester, 'Log Perubahan Kuota Cuti');
    final double usernameY = _y(tester, 'andi');
    final double pengajuanY = _y(tester, 'Pengajuan Cuti');
    final double izinY = _y(tester, 'Izin Keluar');
    final double riwayatY = _y(tester, 'Riwayat Cuti & Izin Keluar');

    expect(leaderY, lessThan(liburY));
    expect(liburY, lessThan(logY));
    expect(logY, lessThan(usernameY));
    expect(usernameY, lessThan(pengajuanY));
    expect(pengajuanY, closeTo(izinY, 4));
    expect(izinY, lessThan(riwayatY));
  });

  testWidgets('tabel Head/Atasan Divisi Pemberi Izin Cuti menampilkan nama dan jabatan', (
    WidgetTester tester,
  ) async {
    final http.Client client = MockClient((http.Request request) async {
      if (request.url.path.endsWith('/leave_leaders.php')) {
        return http.Response(
          jsonEncode(<String, dynamic>{
            'success': true,
            'leaders': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 1,
                'user_id': 9,
                'username': 'andi',
                'nama_lengkap': 'Andi Pratama',
                'jabatan': 'Kepala Bagian',
                'is_head_divisi': true,
              },
              <String, dynamic>{
                'id': 2,
                'user_id': 10,
                'username': 'lama',
                'nama_lengkap': 'Leader Lama',
                'jabatan': 'GM',
                'is_head_divisi': false,
              },
            ],
            'eligible_users': <dynamic>[],
          }),
          200,
        );
      }
      return http.Response('', 404);
    });

    await tester.pumpWidget(
      MaterialApp(
        home: LayananCutiScreen(
          httpClient: client,
          cutiLoader: () async => const <RiwayatCutiItem>[],
          izinLoader: () async => const <IzinKeluarItem>[],
        ),
      ),
    );
    await pumpHinggaTenang(tester);

    expect(find.text('Jabatan'), findsOneWidget);
    expect(find.text('Andi Pratama'), findsOneWidget);
    expect(find.text('Leader Lama'), findsNothing);
    expect(find.text('Kepala Bagian'), findsOneWidget);
  });

  testWidgets('tombol aksi tidak menampilkan badge status', (
    WidgetTester tester,
  ) async {
    final http.Client client = _statusClient();
    final List<RiwayatCutiItem> cuti = <RiwayatCutiItem>[
      RiwayatCutiItem(
        id: 1,
        type: 'Cuti Tahunan',
        leavFrom: '2026-11-20',
        leavTo: '2026-11-21',
        status: 'approved',
        createdAt: '2026-11-25T10:00:00',
      ),
    ];
    final List<IzinKeluarItem> izin = <IzinKeluarItem>[
      IzinKeluarItem(
        id: 2,
        employeeId: 3,
        tanggal: '2026-11-26',
        jamKeluar: '10:00',
        jamKembali: '12:00',
        kembaliKeKantor: true,
        kategori: 'Keperluan Pribadi',
        alasan: 'Acara keluarga',
        status: 'pending',
        catatanHr: '',
        namaKaryawan: 'Andi Pratama',
        createdAt: '2026-11-26T09:00:00',
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: LayananCutiScreen(
          httpClient: client,
          cutiLoader: () async => cuti,
          izinLoader: () async => izin,
        ),
      ),
    );
    await pumpHinggaTenang(tester);

    final Finder kartuCuti = find.ancestor(
      of: find.text('Pengajuan Cuti'),
      matching: find.byType(Card),
    );
    final Finder kartuIzin = find.ancestor(
      of: find.text('Izin Keluar'),
      matching: find.byType(Card),
    );
    expect(
      find.descendant(of: kartuCuti, matching: find.byType(StatusBadge)),
      findsNothing,
    );
    expect(
      find.descendant(of: kartuIzin, matching: find.byType(StatusBadge)),
      findsNothing,
    );
  });

  testWidgets('tombol aksi tanpa pengajuan tidak menampilkan badge', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: LayananCutiScreen(
          httpClient: _statusClient(),
          cutiLoader: () async => const <RiwayatCutiItem>[],
          izinLoader: () async => const <IzinKeluarItem>[],
        ),
      ),
    );
    await pumpHinggaTenang(tester);

    final Finder kartuCuti = find.ancestor(
      of: find.text('Pengajuan Cuti'),
      matching: find.byType(Card),
    );
    final Finder kartuIzin = find.ancestor(
      of: find.text('Izin Keluar'),
      matching: find.byType(Card),
    );
    expect(
      find.descendant(of: kartuCuti, matching: find.text('Menunggu')),
      findsNothing,
    );
    expect(
      find.descendant(of: kartuIzin, matching: find.text('Menunggu')),
      findsNothing,
    );
  });

  testWidgets('navigasi bawah lima slot identik untuk HR, leader, dan employee', (
    WidgetTester tester,
  ) async {
    for (final String role in <String>['employee', 'leader', 'hr']) {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString('role', role);
      await prefs.setBool(
        AppSession.isLeaveLeaderPrefKey,
        role == 'leader',
      );
      AppSession.role = null;
      AppSession.isLeaveLeader = false;

      await tester.pumpWidget(const MaterialApp(home: MainScreen()));
      await pumpHinggaTenang(tester);

      final Finder nav = find.byType(GlassBottomNav);
      final List<String> labels = tester
          .widgetList<Text>(find.descendant(of: nav, matching: find.byType(Text)))
          .map((Text widget) => widget.data ?? '')
          .toList();
      final String expected = 'Profile';
      expect(labels, <String>[
        'Pengumuman',
        'Cuti & Izin',
        'Room Chat',
        expected,
        'Absen',
      ]);
      expect(tester.widget<GlassBottomNav>(nav).currentIndex, 2);

      await tester.pumpWidget(const SizedBox.shrink());
      await pumpHinggaTenang(tester);
    }
  });

  testWidgets('menu Riwayat Cuti & Izin Keluar HR membuka halaman semua karyawan', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(
        home: SettingsScreen(isHr: true, canApprove: false),
      ),
    );
    await pumpHinggaTenang(tester);

    await tester.tap(find.text('Cuti, Izin & Persetujuan'));
    await pumpHinggaTenang(tester);

    expect(find.text('Kelola Kuota Cuti'), findsOneWidget);
    final Finder menu = find.text('Riwayat Cuti & Izin Keluar');
    expect(menu, findsOneWidget);
    expect(
      tester.getTopLeft(menu).dy,
      greaterThan(tester.getTopLeft(find.text('Kelola Kuota Cuti')).dy),
    );

    await tester.tap(menu);
    await pumpHinggaTenang(tester);
    expect(find.byType(RiwayatCutiIzinSemuaScreen), findsOneWidget);
  });

  testWidgets('menu Riwayat Cuti & Izin Keluar hanya untuk leader', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      const MaterialApp(home: MenuLainnyaScreen(isLeader: true)),
    );
    await pumpHinggaTenang(tester);
    expect(find.text('Riwayat Cuti & Izin Keluar'), findsOneWidget);

    await tester.pumpWidget(
      const MaterialApp(home: MenuLainnyaScreen(isLeader: false)),
    );
    await pumpHinggaTenang(tester);
    expect(find.text('Riwayat Cuti & Izin Keluar'), findsNothing);
  });

  testWidgets('memilih ulang tab Cuti & Izin menyegarkan kuota', (
    WidgetTester tester,
  ) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString('role', 'employee');
    AppSession.role = null;
    LeaveBalanceService.applyQuota(null);

    int pemberitahuan = 0;
    void dengar() => pemberitahuan++;
    LeaveBalanceService.quotaRevision.addListener(dengar);
    addTearDown(
      () => LeaveBalanceService.quotaRevision.removeListener(dengar),
    );

    await tester.pumpWidget(const MaterialApp(home: MainScreen()));
    await pumpHinggaTenang(tester);

    await tester.tap(find.text('Cuti & Izin'));
    await pumpHinggaTenang(tester);
    final int sebelum = pemberitahuan;

    await tester.tap(find.text('Cuti & Izin'));
    await pumpHinggaTenang(tester);

    expect(pemberitahuan, greaterThan(sebelum));
  });
}

http.Client _statusClient() {
  return MockClient((http.Request request) async => http.Response('', 404));
}

double _y(WidgetTester tester, String teks) {
  return tester.getCenter(find.text(teks).first).dy;
}
