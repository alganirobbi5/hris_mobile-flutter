import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hris_mobile/widgets/lanyard_card.dart';

void main() {
  testWidgets('kartu tidak overflow di layar sempit', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: LanyardCard(
              nama: 'Nama Karyawan Yang Cukup Panjang',
              role: 'Kepala Bagian Administrasi',
              companyName: 'PT Contoh Maju Sejahtera',
              companyCode: 'CMJ-2026',
              email: 'karyawan@example.com',
              username: 'karyawan.panjang',
              divisi: 'Divisi Sumber Daya Manusia',
              departemen: 'Departemen Operasional',
              idKaryawan: '#123',
              mobileNo: '08123456789',
              statusAktif: true,
              initials: 'NK',
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);

    await tester.tap(find.byType(LanyardCard));
    await tester.pump(const Duration(milliseconds: 900));

    expect(tester.takeException(), isNull);
  });
}
