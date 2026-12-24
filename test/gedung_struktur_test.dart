import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hris_mobile/services/struktur_company.dart';
import 'package:hris_mobile/widgets/gedung_struktur.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  final List<StrukturDivisi> struktur = StrukturCompany.build(
    divisi: const <StrukturUnit>[
      StrukturUnit(id: 1, name: 'Marketing'),
      StrukturUnit(id: 2, name: 'ICT'),
      StrukturUnit(id: 3, name: 'Umum'),
    ],
    departemen: const <StrukturUnit>[
      StrukturUnit(id: 11, name: 'Penjualan', divisionIds: <int>[1]),
      StrukturUnit(id: 12, name: 'Digital', divisionIds: <int>[1]),
      StrukturUnit(id: 21, name: 'Aplikasi', divisionIds: <int>[2]),
    ],
    jabatan: const <StrukturUnit>[StrukturUnit(id: 5, name: 'Staff')],
    karyawan: <StrukturEmployeeInput>[
      const StrukturEmployeeInput(
        id: 1,
        nama: 'Laras Pratiwi',
        departmentId: 11,
        designationId: 5,
      ),
      for (int i = 0; i < 12; i++)
        StrukturEmployeeInput(
          id: 100 + i,
          nama: 'Fajar $i',
          departmentId: 21,
          designationId: 5,
        ),
    ],
  );

  Future<void> pasang(
    WidgetTester tester, {
    Size ukuran = const Size(390, 844),
    ValueChanged<int>? onUbahDepartemen,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = ukuran;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GedungStruktur(
            namaPerusahaan: 'PT Contoh',
            struktur: struktur,
            bod: const <StrukturKaryawan>[],
            ketuaDivisi: (int id) => id == 2 ? 'Budi Santoso' : '',
            onRefresh: () async {},
            onUbahDepartemen: onUbahDepartemen,
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('divisi menjadi lantai dan departemen kosong ditandai', (
    WidgetTester tester,
  ) async {
    await pasang(tester);
    expect(
      find.text('13 karyawan, 3 divisi, 3 departemen, 1 jabatan'),
      findsOneWidget,
    );
    expect(find.text('Head: Budi Santoso, 12 orang'), findsOneWidget);
    expect(find.text('Kosong'), findsOneWidget);
    expect(find.text('Belum ada departemen'), findsOneWidget);
  });

  testWidgets('ruangan membuka daftar karyawan dan tombol edit', (
    WidgetTester tester,
  ) async {
    int? diubah;
    await pasang(tester, onUbahDepartemen: (int id) => diubah = id);
    await tester.tap(find.text('Penjualan'));
    await tester.pumpAndSettle();
    expect(find.text('Laras Pratiwi'), findsOneWidget);
    expect(find.text('Staff (1)'), findsOneWidget);
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    expect(diubah, 11);
  });

  testWidgets('pencarian nama hanya menyisakan ruangan yang cocok', (
    WidgetTester tester,
  ) async {
    await pasang(tester);
    await tester.enterText(find.byType(TextField), 'laras');
    await tester.pump();
    expect(find.text('Penjualan'), findsOneWidget);
    expect(find.text('Digital'), findsNothing);
    expect(find.text('ICT'), findsNothing);
    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pump();
    expect(find.text('Tidak ada yang cocok dengan "zzz".'), findsOneWidget);
  });

  testWidgets('lift menggulir ke lantai yang dipilih', (
    WidgetTester tester,
  ) async {
    await pasang(tester, ukuran: const Size(360, 420));
    final double awal = tester.getTopLeft(find.text('Umum')).dy;
    final Finder tombol = find.byTooltip('Lantai 1, Umum');
    await tester.ensureVisible(tombol);
    await tester.pumpAndSettle();
    await tester.tap(tombol);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('Umum')).dy, lessThan(awal));
  });

  testWidgets('gedung tidak meluber di berbagai ukuran layar', (
    WidgetTester tester,
  ) async {
    for (final Size u in const <Size>[
      Size(320, 568),
      Size(800, 360),
      Size(1280, 800),
    ]) {
      await pasang(tester, ukuran: u);
      expect(tester.takeException(), isNull, reason: '$u');
    }
  });
}
