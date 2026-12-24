import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'helpers/pump.dart';
import 'package:hris_mobile/screens/layanan_cuti_screen.dart';
import 'package:hris_mobile/screens/personal_cuti_izin_history_screen.dart';
import 'package:hris_mobile/screens/riwayat_cuti_izin_semua_screen.dart';
import 'package:hris_mobile/services/app_session.dart';
import 'package:hris_mobile/services/holidays_service.dart';
import 'package:hris_mobile/services/izin_keluar_service.dart';
import 'package:hris_mobile/services/kuota_cuti_log_service.dart';
import 'package:hris_mobile/services/leave_balance.dart';
import 'package:hris_mobile/services/riwayat_cuti_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void _besarLayar(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 1200);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppSession.clear();
    LeaveBalanceService.applyQuota(null);
    AppSession.username = null;
  });

  RiwayatCutiItem cuti() => const RiwayatCutiItem(
        id: 11,
        type: 'Cuti Tahunan',
        leavFrom: '2026-11-20',
        leavTo: '2026-11-22',
        status: 'approved',
        alasan: 'Liburan keluarga',
        targetLeaderName: 'Leader Satu',
        approvedByName: 'Admin HR',
        createdAt: '2026-11-19T08:00:00Z',
      );

  IzinKeluarItem izin() => const IzinKeluarItem(
        id: 21,
        employeeId: 3,
        tanggal: '2026-11-25',
        jamKeluar: '10:30:00',
        jamKembali: '12:00:00',
        kembaliKeKantor: true,
        kategori: 'Tugas Luar Kantor',
        alasan: 'Menemui klien',
        status: 'rejected',
        catatanHr: 'Selesaikan laporan dulu',
        namaKaryawan: 'Andi Pratama',
        approvedByName: 'Admin HR',
        targetLeaderName: 'Leader Satu',
        createdAt: '2026-11-25T09:00:00Z',
      );

  testWidgets('halaman Cuti & Izin menampilkan judul dan kedua riwayat', (
    WidgetTester tester,
  ) async {
    _besarLayar(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: LayananCutiScreen(
          cutiLoader: () async => <RiwayatCutiItem>[cuti()],
          izinLoader: () async => <IzinKeluarItem>[izin()],
        ),
      ),
    );
    await pumpHinggaTenang(tester);

    expect(find.text('Riwayat Cuti & Izin Keluar'), findsOneWidget);
    expect(find.text('Cuti Tahunan'), findsOneWidget);
    expect(find.text('Tugas Luar Kantor'), findsWidgets);
    expect(find.textContaining('20 Nov 2026 - 22 Nov 2026 • 3 hari'), findsOneWidget);
    expect(find.textContaining('25 Nov 2026 • 10:30 - 12:00'), findsOneWidget);
    expect(find.text('Alasan: Liburan keluarga'), findsOneWidget);
    expect(find.text('Alasan: Menemui klien'), findsOneWidget);
    expect(find.text('Ditujukan ke: Leader Satu'), findsNWidgets(2));
    expect(find.text('Disetujui oleh Admin HR'), findsOneWidget);
    expect(find.text('Ditolak oleh Admin HR'), findsOneWidget);
    expect(find.text('Catatan: Selesaikan laporan dulu'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'History'), findsOneWidget);

    final double izinY = tester.getCenter(find.text('Tugas Luar Kantor').last).dy;
    final double cutiY = tester.getCenter(find.text('Cuti Tahunan')).dy;
    expect(izinY, lessThan(cutiY));
  });

  testWidgets('filter chip menyaring riwayat cuti dan izin keluar', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: LayananCutiScreen(
          cutiLoader: () async => <RiwayatCutiItem>[cuti()],
          izinLoader: () async => <IzinKeluarItem>[izin()],
        ),
      ),
    );
    await pumpHinggaTenang(tester);

    final Finder tombolCuti =
        find.widgetWithText(ElevatedButton, 'Riwayat Cuti');
    await tester.scrollUntilVisible(
      tombolCuti,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(tombolCuti);
    await tester.pump();

    expect(find.text('Cuti Tahunan'), findsWidgets);
    expect(find.text('Ditolak oleh Admin HR'), findsNothing);

    final Finder tombolIzin =
        find.widgetWithText(ElevatedButton, 'Riwayat Izin Keluar').last;
    await tester.scrollUntilVisible(
      tombolIzin,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(tombolIzin);
    await tester.pump();

    expect(find.text('Cuti Tahunan'), findsNothing);
    expect(find.text('Ditolak oleh Admin HR'), findsOneWidget);
  });

  testWidgets('riwayat menampilkan pengajuan yang masih menunggu', (
    WidgetTester tester,
  ) async {
    _besarLayar(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: LayananCutiScreen(
          cutiLoader: () async => <RiwayatCutiItem>[
            const RiwayatCutiItem(
              id: 12,
              type: 'Cuti Menunggu',
              leavFrom: '2026-11-26',
              leavTo: '2026-11-26',
              status: '1',
              createdAt: '2026-11-25T10:00:00Z',
            ),
          ],
          izinLoader: () async => <IzinKeluarItem>[
            IzinKeluarItem(
              id: 22,
              employeeId: 3,
              tanggal: '2026-11-26',
              jamKeluar: '08:00:00',
              jamKembali: '10:00:00',
              kembaliKeKantor: true,
              kategori: 'Izin Menunggu',
              alasan: 'Urusan pribadi',
              status: 'pending',
              catatanHr: '',
              namaKaryawan: 'Andi Pratama',
              createdAt: '2026-11-25T10:00:00Z',
            ),
          ],
        ),
      ),
    );
    await pumpHinggaTenang(tester);

    expect(find.text('Cuti Menunggu'), findsWidgets);
    expect(find.text('Izin Menunggu'), findsWidgets);
    expect(
      find.text('Belum ada riwayat cuti & izin keluar'),
      findsNothing,
    );
  });

  testWidgets('empty state saat kedua riwayat kosong', (
    WidgetTester tester,
  ) async {
    _besarLayar(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: LayananCutiScreen(
          cutiLoader: () async => const <RiwayatCutiItem>[],
          izinLoader: () async => const <IzinKeluarItem>[],
        ),
      ),
    );
    await pumpHinggaTenang(tester);

    expect(
      find.text('Belum ada riwayat cuti & izin keluar'),
      findsOneWidget,
    );
  });

  testWidgets('badge kategori dan jam tampil pada kartu riwayat cuti', (
    WidgetTester tester,
  ) async {
    _besarLayar(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: LayananCutiScreen(
          cutiLoader: () async => <RiwayatCutiItem>[
            const RiwayatCutiItem(
              id: 13,
              type: 'Cuti Setengah Hari',
              leavFrom: '2026-11-30',
              leavTo: '2026-11-30',
              status: 'approved',
              category: 'Cuti Setengah Hari',
              startTime: '08:00',
              endTime: '12:00',
              createdAt: '2026-11-29T08:00:00Z',
            ),
          ],
          izinLoader: () async => const <IzinKeluarItem>[],
        ),
      ),
    );
    await pumpHinggaTenang(tester);

    expect(find.text('Kategori: Cuti Setengah Hari'), findsOneWidget);
    expect(find.text('Jam: 08:00 - 12:00'), findsOneWidget);
  });

  testWidgets('HR tidak melihat daftar riwayat cuti karyawan lain', (
    WidgetTester tester,
  ) async {
    _besarLayar(tester);
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString('role', 'hr');
    AppSession.role = null;

    int pageCalls = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: LayananCutiScreen(
          httpClient: MockClient(
            (http.Request request) async => http.Response('', 404),
          ),
          cutiLoader: () async => const <RiwayatCutiItem>[],
          izinLoader: () async => const <IzinKeluarItem>[],
          holidayLoader: () async => const <HolidayItem>[],
          logLoader: () async => const <KuotaCutiLogItem>[],
          pageLoader: ({
            required int page,
            required int limit,
            String? search,
            String? date,
            String? category,
            String? department,
          }) async {
            pageCalls++;
            return RiwayatCutiPage(
              items: const <RiwayatCutiItem>[],
              page: page,
              totalPages: 1,
              total: 0,
            );
          },
        ),
      ),
    );
    await pumpHinggaTenang(tester);

    expect(pageCalls, 0);
    expect(find.text('Cari Nama / Judul'), findsNothing);
    expect(find.text('Filter Tanggal'), findsNothing);
    expect(find.text('Hal.'), findsNothing);
    expect(find.widgetWithText(OutlinedButton, 'History'), findsOneWidget);
  });

  testWidgets('HR melihat log perubahan kuota cuti', (
    WidgetTester tester,
  ) async {
    _besarLayar(tester);
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString('role', 'hr');
    AppSession.role = 'hr';

    await tester.pumpWidget(
      MaterialApp(
        home: LayananCutiScreen(
          httpClient: MockClient(
            (http.Request request) async => http.Response('', 404),
          ),
          cutiLoader: () async => const <RiwayatCutiItem>[],
          izinLoader: () async => const <IzinKeluarItem>[],
          holidayLoader: () async => const <HolidayItem>[],
          pageLoader: ({
            required int page,
            required int limit,
            String? search,
            String? date,
            String? category,
            String? department,
          }) async =>
              RiwayatCutiPage(
                items: const <RiwayatCutiItem>[],
                page: page,
                totalPages: 1,
                total: 0,
              ),
          logLoader: () async => <KuotaCutiLogItem>[
            const KuotaCutiLogItem(
              tanggal: '2026-11-30T08:00:00Z',
              employeeName: 'Andi Pratama',
              mode: 'tambah',
              days: '2',
              sebelum: '10',
              sesudah: '12',
              reason: 'Penyesuaian kuota tahunan',
            ),
          ],
        ),
      ),
    );
    await pumpHinggaTenang(tester);
    await tester.drag(find.byType(ListView).first, const Offset(0, -1800));
    await pumpHinggaTenang(tester);

    expect(find.text('Log Perubahan Kuota Cuti'), findsOneWidget);
    expect(find.text('Alasan: Penyesuaian kuota tahunan'), findsOneWidget);
  });

  testWidgets('karyawan tidak melihat filter dan pagination riwayat cuti', (
    WidgetTester tester,
  ) async {
    await _expectTanpaFilterPagination(tester, 'employee');
  });

  testWidgets('leader tidak melihat filter dan pagination riwayat cuti', (
    WidgetTester tester,
  ) async {
    await _expectTanpaFilterPagination(tester, 'leader');
  });

  testWidgets('kartu username dan sisa kuota tampil di atas tombol aksi', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    AppSession.username = 'andi';
    await tester.pumpWidget(
      MaterialApp(
        home: LayananCutiScreen(
          httpClient: MockClient(
            (http.Request request) async => http.Response('', 404),
          ),
          cutiLoader: () async => const <RiwayatCutiItem>[],
          izinLoader: () async => const <IzinKeluarItem>[],
          holidayLoader: () async => const <HolidayItem>[],
          logLoader: () async => const <KuotaCutiLogItem>[],
          quotaLoader: () async => const MyLeaveQuota(
            remainingDays: 11.5,
            username: 'andi.hr',
            employeeId: 3,
          ),
        ),
      ),
    );
    await pumpHinggaTenang(tester);

    expect(find.text('andi'), findsOneWidget);
    expect(find.text('11.5 Hari'), findsOneWidget);
    expect(find.text('Nama Karyawan'), findsOneWidget);
    expect(find.text('Sisa Kuota Cuti'), findsOneWidget);
    expect(
      tester.getBottomLeft(find.text('Hari Libur Terdekat')).dy,
      lessThan(tester.getTopLeft(find.text('Log Perubahan Kuota Cuti')).dy),
    );
    expect(
      tester.getBottomLeft(find.text('Log Perubahan Kuota Cuti')).dy,
      lessThan(tester.getTopLeft(find.text('andi')).dy),
    );
    expect(
      tester.getBottomLeft(find.text('andi')).dy,
      lessThan(tester.getTopLeft(find.text('Pengajuan Cuti')).dy),
    );
  });

  testWidgets('kuota dimuat ulang saat notifikasi refresh diterima', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    int pemanggilan = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: LayananCutiScreen(
          httpClient: MockClient(
            (http.Request request) async => http.Response('', 404),
          ),
          cutiLoader: () async => const <RiwayatCutiItem>[],
          izinLoader: () async => const <IzinKeluarItem>[],
          holidayLoader: () async => const <HolidayItem>[],
          logLoader: () async => const <KuotaCutiLogItem>[],
          quotaLoader: () async {
            pemanggilan++;
            return MyLeaveQuota(
              remainingDays: pemanggilan == 1 ? 12 : 11.5,
              username: 'andi',
            );
          },
        ),
      ),
    );
    await pumpHinggaTenang(tester);

    expect(find.text('12 Hari'), findsOneWidget);

    LeaveBalanceService.refresh();
    await pumpHinggaTenang(tester);

    expect(pemanggilan, greaterThanOrEqualTo(2));
    expect(find.text('11.5 Hari'), findsOneWidget);
  });

  testWidgets('tombol Izin Keluar akun HR membuka form pengajuan', (
    WidgetTester tester,
  ) async {
    await _expectFormPengajuanUntukRole(tester, 'hr');
  });

  testWidgets('tombol Izin Keluar akun Employee membuka form yang sama', (
    WidgetTester tester,
  ) async {
    await _expectFormPengajuanUntukRole(tester, 'employee');
  });

  testWidgets('riwayat pribadi hanya 3 item dan History membuka seluruh riwayat', (
    WidgetTester tester,
  ) async {
    _besarLayar(tester);
    final List<RiwayatCutiItem> cuti = <RiwayatCutiItem>[
      for (int i = 1; i <= 4; i++)
        RiwayatCutiItem(
          id: i,
          type: 'Cuti $i',
          leavFrom: '2026-11-0$i',
          leavTo: '2026-11-0$i',
          status: 'approved',
          createdAt: '2026-11-0${i}T08:00:00Z',
        ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: LayananCutiScreen(
          cutiLoader: () async => cuti,
          izinLoader: () async => const <IzinKeluarItem>[],
        ),
      ),
    );
    await pumpHinggaTenang(tester);

    expect(find.widgetWithText(OutlinedButton, 'History'), findsOneWidget);
    expect(find.text('Cuti 4'), findsOneWidget);
    expect(find.text('Cuti 1'), findsNothing);

    await tester.ensureVisible(find.widgetWithText(OutlinedButton, 'History'));
    await tester.drag(find.byType(ListView).first, const Offset(0, -150));
    await pumpHinggaTenang(tester);
    await tester.tap(find.widgetWithText(OutlinedButton, 'History'));
    await pumpHinggaTenang(tester);

    expect(find.byType(PersonalCutiIzinHistoryScreen), findsOneWidget);
    expect(find.text('Cuti 1'), findsOneWidget);
    expect(find.text('Cuti 4'), findsOneWidget);
  });

  testWidgets('riwayat pribadi HR hanya menampilkan pengajuan akun sendiri', (
    WidgetTester tester,
  ) async {
    _besarLayar(tester);
    AppSession.employeeId = 3;
    AppSession.userId = 7;

    await tester.pumpWidget(
      MaterialApp(
        home: LayananCutiScreen(
          cutiLoader: () async => <RiwayatCutiItem>[
            const RiwayatCutiItem(
              id: 1,
              type: 'Cuti Sendiri',
              leavFrom: '2026-11-20',
              leavTo: '2026-11-20',
              status: 'approved',
              employeeId: 3,
              createdAt: '2026-11-20T08:00:00Z',
            ),
            const RiwayatCutiItem(
              id: 2,
              type: 'Cuti User Sendiri',
              leavFrom: '2026-11-21',
              leavTo: '2026-11-21',
              status: 'approved',
              userId: 7,
              createdAt: '2026-11-21T08:00:00Z',
            ),
            const RiwayatCutiItem(
              id: 3,
              type: 'Cuti Orang Lain',
              leavFrom: '2026-11-22',
              leavTo: '2026-11-22',
              status: 'approved',
              employeeId: 9,
              userId: 11,
              createdAt: '2026-11-22T08:00:00Z',
            ),
          ],
          izinLoader: () async => <IzinKeluarItem>[
            const IzinKeluarItem(
              id: 4,
              employeeId: 3,
              tanggal: '2026-11-23',
              jamKeluar: '08:00',
              jamKembali: '10:00',
              kembaliKeKantor: true,
              kategori: 'Izin Sendiri',
              alasan: '',
              status: 'approved',
              catatanHr: '',
              namaKaryawan: 'Andi',
              createdAt: '2026-11-23T08:00:00Z',
            ),
            const IzinKeluarItem(
              id: 5,
              employeeId: 9,
              tanggal: '2026-11-24',
              jamKeluar: '08:00',
              jamKembali: '10:00',
              kembaliKeKantor: true,
              kategori: 'Izin Orang Lain',
              alasan: '',
              status: 'approved',
              catatanHr: '',
              namaKaryawan: 'Budi',
              createdAt: '2026-11-24T08:00:00Z',
            ),
          ],
        ),
      ),
    );
    await pumpHinggaTenang(tester);

    expect(find.text('Cuti Sendiri'), findsOneWidget);
    expect(find.text('Cuti User Sendiri'), findsOneWidget);
    expect(find.text('Izin Sendiri'), findsOneWidget);
    expect(find.text('Cuti Orang Lain'), findsNothing);
    expect(find.text('Izin Orang Lain'), findsNothing);
  });

  testWidgets('riwayat semua karyawan membatasi 10 item dan History menampilkan semuanya', (
    WidgetTester tester,
  ) async {
    _besarLayar(tester);
    final List<RiwayatCutiItem> cuti = <RiwayatCutiItem>[
      for (int i = 1; i <= 12; i++)
        RiwayatCutiItem(
          id: i,
          type: 'Cuti $i',
          leavFrom: '2026-11-${i.toString().padLeft(2, '0')}',
          leavTo: '2026-11-${i.toString().padLeft(2, '0')}',
          status: 'approved',
          category: 'Cuti Tahunan',
          employeeName: 'Andi $i',
          createdAt: '2026-11-${i.toString().padLeft(2, '0')}T08:00:00Z',
        ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: RiwayatCutiIzinSemuaScreen(
          cutiLoader: () async => cuti,
          izinLoader: () async => const <IzinKeluarItem>[],
        ),
      ),
    );
    await pumpHinggaTenang(tester);

    expect(find.text('Cuti 12'), findsWidgets);
    expect(find.text('Cuti 1'), findsNothing);

    await tester.drag(find.byType(ListView).last, const Offset(0, -4000));
    await pumpHinggaTenang(tester);
    expect(find.widgetWithText(OutlinedButton, 'History'), findsOneWidget);

    await tester.ensureVisible(find.widgetWithText(OutlinedButton, 'History'));
    await tester.tap(find.widgetWithText(OutlinedButton, 'History'));
    await pumpHinggaTenang(tester);
    await tester.drag(find.byType(ListView).last, const Offset(0, -4000));
    await pumpHinggaTenang(tester);

    expect(find.text('Cuti 1'), findsWidgets);
  });

  testWidgets('filter jenis dan tipe pada riwayat semua karyawan', (
    WidgetTester tester,
  ) async {
    _besarLayar(tester);
    Future<List<RiwayatCutiItem>> cutiLoader() async => <RiwayatCutiItem>[
      const RiwayatCutiItem(
        id: 1,
        type: 'Cuti Tahunan',
        leavFrom: '2026-11-10',
        leavTo: '2026-11-10',
        status: 'approved',
        category: 'Cuti Tahunan',
        createdAt: '2026-11-10T08:00:00Z',
      ),
      const RiwayatCutiItem(
        id: 2,
        type: 'Cuti Sakit',
        leavFrom: '2026-12-10',
        leavTo: '2026-12-10',
        status: 'approved',
        category: 'Cuti Sakit',
        createdAt: '2026-12-10T08:00:00Z',
      ),
    ];
    Future<List<IzinKeluarItem>> izinLoader() async => <IzinKeluarItem>[
      const IzinKeluarItem(
        id: 3,
        employeeId: 3,
        tanggal: '2026-11-11',
        jamKeluar: '08:00',
        jamKembali: '10:00',
        kembaliKeKantor: true,
        kategori: 'Keperluan Pribadi',
        alasan: '',
        status: 'approved',
        catatanHr: '',
        namaKaryawan: 'Andi',
        createdAt: '2026-11-11T08:00:00Z',
      ),
      const IzinKeluarItem(
        id: 4,
        employeeId: 4,
        tanggal: '2026-12-11',
        jamKeluar: '08:00',
        jamKembali: '10:00',
        kembaliKeKantor: true,
        kategori: 'Tugas Luar Kantor',
        alasan: '',
        status: 'approved',
        catatanHr: '',
        namaKaryawan: 'Budi',
        createdAt: '2026-12-11T08:00:00Z',
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: RiwayatCutiIzinSemuaScreen(
          cutiLoader: cutiLoader,
          izinLoader: izinLoader,
        ),
      ),
    );
    await pumpHinggaTenang(tester);

    expect(find.text('Cuti Tahunan'), findsWidgets);
    expect(find.text('Keperluan Pribadi'), findsWidgets);

    await tester.ensureVisible(find.text('Riwayat Cuti'));
    await tester.tap(find.text('Riwayat Cuti'));
    await pumpHinggaTenang(tester);
    expect(find.text('Keperluan Pribadi'), findsNothing);
    expect(find.text('Cuti Sakit'), findsWidgets);
    expect(find.text('Tipe Cuti'), findsOneWidget);

    final Finder tipeCuti = find.byType(DropdownButtonFormField<String>).last;
    await tester.ensureVisible(tipeCuti);
    await tester.tap(tipeCuti);
    await pumpHinggaTenang(tester);
    await tester.tap(find.text('Cuti Sakit').last);
    await pumpHinggaTenang(tester);
    expect(find.text('Cuti Tahunan'), findsNothing);

    await tester.ensureVisible(find.text('Riwayat Cuti'));
    await tester.tap(find.text('Riwayat Cuti'));
    await pumpHinggaTenang(tester);
    expect(find.text('Keperluan Pribadi'), findsWidgets);

    await tester.ensureVisible(find.text('Riwayat Izin Keluar'));
    await tester.tap(find.text('Riwayat Izin Keluar'));
    await pumpHinggaTenang(tester);
    expect(find.text('Tipe Izin Keluar'), findsOneWidget);
    expect(find.text('Cuti Sakit'), findsNothing);
  });

  Widget layananCutiDenganLog(List<KuotaCutiLogItem> log) {
    return MaterialApp(
      home: LayananCutiScreen(
        httpClient: MockClient(
          (http.Request request) async => http.Response('', 404),
        ),
        cutiLoader: () async => const <RiwayatCutiItem>[],
        izinLoader: () async => const <IzinKeluarItem>[],
        holidayLoader: () async => const <HolidayItem>[],
        quotaLoader: () async => const MyLeaveQuota(
          remainingDays: 12,
          username: 'andi',
        ),
        logLoader: () async => log,
      ),
    );
  }

  KuotaCutiLogItem logKe(int i) => KuotaCutiLogItem(
        tanggal: '2026-11-2${i}T08:00:00Z',
        employeeName: 'Andi',
        mode: i.isEven ? 'kurang' : 'tambah',
        days: '$i',
        sebelum: '10',
        sesudah: '${10 + i}',
        reason: 'Alasan $i',
        hrName: 'HR Satu',
      );

  testWidgets('satu log kuota tampil tanpa area gulir', (
    WidgetTester tester,
  ) async {
    _besarLayar(tester);
    await tester.pumpWidget(layananCutiDenganLog(<KuotaCutiLogItem>[logKe(1)]));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Alasan: Alasan 1'), findsOneWidget);
    expect(find.byType(Scrollbar), findsNothing);
    expect(find.byType(ListView), findsOneWidget);
  });

  testWidgets('lebih dari satu log kuota baru memakai area gulir', (
    WidgetTester tester,
  ) async {
    _besarLayar(tester);
    await tester.pumpWidget(
      layananCutiDenganLog(<KuotaCutiLogItem>[logKe(2), logKe(1)]),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Alasan: Alasan 2'), findsOneWidget);
    expect(find.byType(Scrollbar), findsOneWidget);
    expect(find.byType(ListView), findsNWidgets(2));
  });
}

Future<void> _expectTanpaFilterPagination(
  WidgetTester tester,
  String role,
) async {
  _besarLayar(tester);
  final SharedPreferences prefs = await SharedPreferences.getInstance();
  await prefs.setString('role', role);
  if (role == 'leader') {
    await prefs.setBool(AppSession.isLeaveLeaderPrefKey, true);
  }
  AppSession.role = null;

  int cutiCalls = 0;
  int pageCalls = 0;
  await tester.pumpWidget(
    MaterialApp(
      home: LayananCutiScreen(
        httpClient: MockClient(
          (http.Request request) async => http.Response('', 404),
        ),
        cutiLoader: () async {
          cutiCalls++;
          return <RiwayatCutiItem>[
            const RiwayatCutiItem(
              id: 11,
              type: 'Cuti Tahunan',
              leavFrom: '2026-11-20',
              leavTo: '2026-11-22',
              status: 'approved',
              createdAt: '2026-11-19T08:00:00Z',
            ),
          ];
        },
        izinLoader: () async => const <IzinKeluarItem>[],
        holidayLoader: () async => const <HolidayItem>[],
        logLoader: () async => const <KuotaCutiLogItem>[],
        pageLoader: ({
          required int page,
          required int limit,
          String? search,
          String? date,
          String? category,
          String? department,
        }) async {
          pageCalls++;
          return RiwayatCutiPage(
            items: const <RiwayatCutiItem>[],
            page: page,
            totalPages: 1,
            total: 0,
          );
        },
      ),
    ),
  );
  await pumpHinggaTenang(tester);

  expect(cutiCalls, 1);
  expect(pageCalls, 0);
  expect(find.text('Riwayat Cuti & Izin Keluar'), findsOneWidget);
  expect(find.text('Cuti Tahunan'), findsOneWidget);
  expect(find.widgetWithText(OutlinedButton, 'History'), findsOneWidget);
  expect(find.text('Cari Nama / Judul'), findsNothing);
  expect(find.text('Filter Tanggal'), findsNothing);
  expect(find.text('Semua Tipe'), findsNothing);
  expect(find.text('Sebelumnya'), findsNothing);
  expect(find.text('Berikutnya'), findsNothing);
  expect(find.textContaining('Hal.'), findsNothing);
  expect(find.text('Log Perubahan Kuota Cuti'), findsOneWidget);
}

Future<void> _expectFormPengajuanUntukRole(
  WidgetTester tester,
  String role,
) async {
  tester.view.physicalSize = const Size(800, 1400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final SharedPreferences prefs = await SharedPreferences.getInstance();
  await prefs.setString('role', role);
  AppSession.role = null;
  await tester.pumpWidget(
    MaterialApp(
      home: LayananCutiScreen(
        cutiLoader: () async => const <RiwayatCutiItem>[],
        izinLoader: () async => const <IzinKeluarItem>[],
      ),
    ),
  );
  await tester.pump();
  await tester.ensureVisible(find.text('Izin Keluar').first);
  await tester.tap(find.text('Izin Keluar').first);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));

  expect(find.text('Pengajuan Izin Keluar'), findsWidgets);
  expect(find.text('Persetujuan Izin Keluar'), findsNothing);
  expect(find.text('Pilih Head/Atasan Divisi Pemberi Persetujuan'), findsOneWidget);
  expect(find.text('Tanggal'), findsOneWidget);
  expect(find.text('Jam Keluar'), findsOneWidget);
  expect(find.text('Kembali ke kantor setelah selesai'), findsOneWidget);
  expect(find.text('Estimasi Jam Kembali'), findsOneWidget);
  expect(find.text('Kategori'), findsOneWidget);
  expect(find.text('ALASAN / KETERANGAN'), findsOneWidget);
  expect(find.text('Kirim Pengajuan Izin Keluar'), findsOneWidget);
}
