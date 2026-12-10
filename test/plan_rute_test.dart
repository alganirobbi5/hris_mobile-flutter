import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hris_mobile/screens/plan_rute_screen.dart';
import 'package:hris_mobile/services/app_session.dart';
import 'package:hris_mobile/services/plan_rute_service.dart';

import 'helpers/pump.dart';

void main() {
  setUp(() {
    AppSession.role = null;
    AppSession.userId = null;
    AppSession.employeeId = null;
  });

  test('PlanRuteItem membaca data API', () {
    final PlanRuteItem item = PlanRuteItem.fromJson(<String, dynamic>{
      'id': '7',
      'judul': 'Kunjungan klien',
      'tanggal': '2026-12-09',
      'alamat': 'Jl. Sudirman 1',
      'created_by': 'Andi HR',
      'user_id': 3,
    });

    expect(item.id, 7);
    expect(item.judul, 'Kunjungan klien');
    expect(item.tanggalDate, DateTime(2026, 12, 9));
    expect(item.alamat, 'Jl. Sudirman 1');
    expect(item.createdBy, 'Andi HR');
  });

  testWidgets('karyawan melihat agenda sendiri tanpa pembuat', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: PlanRuteScreen(
          loader: () async => const PlanRuteResult(
            isHr: false,
            items: <PlanRuteItem>[
              PlanRuteItem(
                id: 1,
                judul: 'Meeting kantor',
                tanggal: '2026-12-09',
                alamat: 'Kantor Pusat',
              ),
            ],
          ),
        ),
      ),
    );
    await pumpHinggaTenang(tester);

    expect(find.text('Meeting kantor'), findsOneWidget);
    expect(find.text('Kantor Pusat'), findsOneWidget);
    expect(find.textContaining('Dibuat oleh'), findsNothing);
    expect(find.text('Buat Plan'), findsOneWidget);
  });

  testWidgets('HR melihat pembuat agenda dan dapat mencari', (
    WidgetTester tester,
  ) async {
    AppSession.role = 'hr';
    await tester.pumpWidget(
      MaterialApp(
        home: PlanRuteScreen(
          loader: () async => const PlanRuteResult(
            isHr: true,
            items: <PlanRuteItem>[
              PlanRuteItem(
                id: 1,
                judul: 'Kunjungan Bandung',
                tanggal: '2026-12-09',
                alamat: 'Bandung',
                createdBy: 'Andi HR',
              ),
              PlanRuteItem(
                id: 2,
                judul: 'Survey lokasi',
                tanggal: '2026-12-08',
                alamat: 'Jakarta',
                createdBy: 'Budi SLT',
              ),
            ],
          ),
        ),
      ),
    );
    await pumpHinggaTenang(tester);

    expect(find.text('Andi HR'), findsOneWidget);
    expect(find.text('Budi SLT'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'bandung');
    await tester.pump();

    expect(find.text('Kunjungan Bandung'), findsOneWidget);
    expect(find.text('Survey lokasi'), findsNothing);
  });

  testWidgets('mengetuk agenda membuka detail plan', (
    WidgetTester tester,
  ) async {
    AppSession.role = 'hr';
    await tester.pumpWidget(
      MaterialApp(
        home: PlanRuteScreen(
          loader: () async => const PlanRuteResult(
            isHr: true,
            items: <PlanRuteItem>[
              PlanRuteItem(
                id: 1,
                judul: 'Kunjungan Bandung',
                tanggal: '2026-12-09',
                alamat: 'Jl. Asia Afrika 1',
                createdBy: 'Andi HR',
              ),
            ],
          ),
        ),
      ),
    );
    await pumpHinggaTenang(tester);

    await tester.tap(find.text('Kunjungan Bandung'));
    await pumpHinggaTenang(tester);

    expect(find.text('DETAIL ROUTE PLAN'), findsOneWidget);
    expect(find.text('ALAMAT'), findsOneWidget);
    expect(find.text('DIBUAT OLEH'), findsOneWidget);
    expect(find.text('Andi HR'), findsWidgets);
    expect(find.text('Buka di Maps'), findsNothing);
    expect(find.text('Edit'), findsNothing);
    expect(find.text('Hapus'), findsNothing);
  });

  testWidgets('HR hanya dapat membaca Route Plan', (
    WidgetTester tester,
  ) async {
    AppSession.role = 'hr';
    await tester.pumpWidget(
      MaterialApp(
        home: PlanRuteScreen(
          loader: () async => const PlanRuteResult(
            isHr: true,
            items: <PlanRuteItem>[
              PlanRuteItem(
                id: 1,
                judul: 'Agenda Andi',
                tanggal: '2026-12-09',
                alamat: 'Jakarta',
                createdBy: 'Andi HR',
              ),
            ],
          ),
        ),
      ),
    );
    await pumpHinggaTenang(tester);

    expect(find.text('Buat Plan'), findsNothing);
    expect(find.byIcon(Icons.more_horiz_rounded), findsNothing);

    await tester.tap(find.text('Agenda Andi'));
    await pumpHinggaTenang(tester);

    expect(find.text('DETAIL ROUTE PLAN'), findsOneWidget);
    expect(find.text('Buka di Maps'), findsNothing);
    expect(find.text('Edit'), findsNothing);
    expect(find.text('Hapus'), findsNothing);
  });

  testWidgets('urutan agenda bisa dibalik berdasarkan tanggal', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(900, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: PlanRuteScreen(
          loader: () async => const PlanRuteResult(
            isHr: false,
            items: <PlanRuteItem>[
              PlanRuteItem(
                id: 1,
                judul: 'Agenda Lama',
                tanggal: '2026-12-01',
                alamat: 'A',
              ),
              PlanRuteItem(
                id: 2,
                judul: 'Agenda Baru',
                tanggal: '2026-12-09',
                alamat: 'B',
              ),
            ],
          ),
        ),
      ),
    );
    await pumpHinggaTenang(tester);

    expect(
      tester.getTopLeft(find.text('Agenda Baru')).dy,
      lessThan(tester.getTopLeft(find.text('Agenda Lama')).dy),
    );

    await tester.tap(find.text('Terlama'));
    await tester.pump();

    expect(
      tester.getTopLeft(find.text('Agenda Lama')).dy,
      lessThan(tester.getTopLeft(find.text('Agenda Baru')).dy),
    );
  });

  testWidgets('edit Route Plan wajib memberi alasan', (
    WidgetTester tester,
  ) async {
    AppSession.role = 'employee';
    await tester.pumpWidget(
      MaterialApp(
        home: PlanRuteScreen(
          loader: () async => const PlanRuteResult(
            isHr: false,
            items: <PlanRuteItem>[
              PlanRuteItem(
                id: 1,
                judul: 'Agenda A',
                tanggal: '2026-12-09',
                alamat: 'Jakarta',
              ),
            ],
          ),
        ),
      ),
    );
    await pumpHinggaTenang(tester);

    await tester.tap(find.byIcon(Icons.more_horiz_rounded));
    await pumpHinggaTenang(tester);
    await tester.tap(find.text('Edit'));
    await pumpHinggaTenang(tester);

    expect(find.text('Alasan Perubahan'), findsOneWidget);
    await tester.tap(find.text('Lanjutkan'));
    await tester.pump();

    expect(find.text('Alasan wajib diisi.'), findsOneWidget);
    expect(find.text('Edit Plan'), findsNothing);

    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      'Alamat diperbarui',
    );
    await tester.tap(find.text('Lanjutkan'));
    await pumpHinggaTenang(tester);

    expect(find.text('Edit Plan'), findsOneWidget);
  });

  testWidgets('form Route Plan karyawan menyimpan data', (
    WidgetTester tester,
  ) async {
    AppSession.role = 'employee';
    int? savedId;
    String? savedJudul;
    String? savedTanggal;
    String? savedAlamat;
    String? savedDeskripsi;

    await tester.pumpWidget(
      MaterialApp(
        home: PlanRuteScreen(
          loader: () async =>
              const PlanRuteResult(isHr: false, items: <PlanRuteItem>[]),
          saver: ({
            int? id,
            required String judul,
            required String tanggal,
            required String alamat,
            required String deskripsi,
            String? editReason,
          }) async {
            savedId = id;
            savedJudul = judul;
            savedTanggal = tanggal;
            savedAlamat = alamat;
            savedDeskripsi = deskripsi;
          },
        ),
      ),
    );
    await pumpHinggaTenang(tester);

    await tester.tap(find.text('Buat Plan'));
    await pumpHinggaTenang(tester);

    expect(find.text('Plan Baru'), findsOneWidget);
    expect(find.text('Dibuat oleh'), findsNothing);

    await tester.enterText(find.byType(TextFormField).at(0), 'Kunjungan klien');
    await tester.enterText(find.byType(TextFormField).at(1), 'Bertemu klien baru');
    await tester.enterText(find.byType(TextFormField).at(2), 'Jl. Merdeka 10');
    await tester.tap(find.text('Simpan Plan'));
    await pumpHinggaTenang(tester);

    expect(savedId, isNull);
    expect(savedJudul, 'Kunjungan klien');
    expect(savedAlamat, 'Jl. Merdeka 10');
    expect(savedDeskripsi, 'Bertemu klien baru');
    expect(savedTanggal, isNotEmpty);
    expect(find.text('Plan Baru'), findsNothing);
  });
}
