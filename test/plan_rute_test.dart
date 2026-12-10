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
    expect(find.text('Buka di Maps'), findsOneWidget);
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
    expect(find.text('Buka di Maps'), findsOneWidget);
    expect(find.text('Edit'), findsNothing);
    expect(find.text('Hapus'), findsNothing);
  });

  testWidgets('filter bulan menyaring daftar agenda', (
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
                judul: 'Agenda Desember',
                tanggal: '2026-12-09',
                alamat: 'Jakarta',
              ),
              PlanRuteItem(
                id: 2,
                judul: 'Agenda Januari',
                tanggal: '2027-01-05',
                alamat: 'Bandung',
              ),
            ],
          ),
        ),
      ),
    );
    await pumpHinggaTenang(tester);

    expect(find.text('Agenda Desember'), findsOneWidget);
    expect(find.text('Agenda Januari'), findsOneWidget);

    await tester.tap(find.text('Jan 2027'));
    await tester.pump();

    expect(find.text('Agenda Januari'), findsOneWidget);
    expect(find.text('Agenda Desember'), findsNothing);
  });

  testWidgets('form Route Plan karyawan menyimpan data', (
    WidgetTester tester,
  ) async {
    AppSession.role = 'employee';
    int? savedId;
    String? savedJudul;
    String? savedTanggal;
    String? savedAlamat;
    double? savedLatitude;
    double? savedLongitude;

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
            double? latitude,
            double? longitude,
          }) async {
            savedId = id;
            savedJudul = judul;
            savedTanggal = tanggal;
            savedAlamat = alamat;
            savedLatitude = latitude;
            savedLongitude = longitude;
          },
        ),
      ),
    );
    await pumpHinggaTenang(tester);

    await tester.tap(find.text('Buat Plan'));
    await pumpHinggaTenang(tester);

    expect(find.text('Plan Baru'), findsOneWidget);
    expect(find.text('Dibuat oleh'), findsNothing);
    expect(find.text('Tandai di Peta'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(0), 'Kunjungan klien');
    await tester.enterText(find.byType(TextFormField).at(1), 'Jl. Merdeka 10');
    await tester.tap(find.text('Simpan Plan'));
    await pumpHinggaTenang(tester);

    expect(savedId, isNull);
    expect(savedJudul, 'Kunjungan klien');
    expect(savedAlamat, 'Jl. Merdeka 10');
    expect(savedTanggal, isNotEmpty);
    expect(savedLatitude, isNull);
    expect(savedLongitude, isNull);
    expect(find.text('Plan Baru'), findsNothing);
  });
}
