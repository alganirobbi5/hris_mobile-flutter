import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hris_mobile/services/karyawan_service.dart';
import 'package:hris_mobile/widgets/kartu_karyawan_debit.dart';

void main() {
  const KaryawanItem item = KaryawanItem(
    id: 12,
    username: 'andi.hr',
    namaLengkap: 'Andi Pratama',
    email: 'andi@example.com',
    mobileNo: '08123456789',
    statusAktif: true,
    jabatan: 'Kepala Bagian',
    divisi: 'SDM',
    departemen: 'HR',
    nik: '3201010101010001',
    birthDate: '1990-01-01',
    emergencyContactName: 'Ibu Andi',
    emergencyContactPhone: '0812000000',
  );

  testWidgets('kartu debit tampil dan bisa dibalik di layar sempit', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: KartuKaryawanDebit(
              item: item,
              companyName: 'PT Contoh',
              companyCode: 'CMJ-2026',
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Andi Pratama'), findsWidgets);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byType(KartuKaryawanDebit));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));

    expect(find.text('NIK'), findsOneWidget);
    expect(find.text('3201010101010001'), findsOneWidget);
    expect(find.text('Chat WhatsApp'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
