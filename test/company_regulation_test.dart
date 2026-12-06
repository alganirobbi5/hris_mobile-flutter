import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hris_mobile/screens/detail_company_regulation_screen.dart';
import 'package:hris_mobile/widgets/company_regulation_card.dart';
import 'package:hris_mobile/widgets/lampiran_preview.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });

  const Map<String, dynamic> doc = <String, dynamic>{
    'document_number': 'REG-001',
    'judul': 'SOP Cuti',
    'division_name': 'HRD',
    'kategori': 'SOP',
    'deskripsi': 'Aturan cuti tahunan',
    'created_at': '2026-05-01',
    'attachments': <Map<String, dynamic>>[
      <String, dynamic>{
        'url': 'https://example.com/sop.pdf',
        'name': 'sop.pdf',
        'type': 'application/pdf',
      },
      <String, dynamic>{
        'url': 'https://example.com/foto.jpg',
        'name': 'foto.jpg',
        'type': 'image/jpeg',
      },
    ],
  };

  testWidgets('card regulasi menampilkan info utama dan aksi HR', (
    WidgetTester tester,
  ) async {
    bool tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: CompanyRegulationCard(
              doc: doc,
              onTap: () => tapped = true,
              isHr: true,
              featured: true,
              onEdit: () {},
              onDelete: () {},
            ),
          ),
        ),
      ),
    );

    expect(find.text('REG-001'), findsOneWidget);
    expect(find.text('SOP Cuti'), findsOneWidget);
    expect(find.text('HRD, SOP'), findsOneWidget);
    expect(find.text('DOKUMEN UTAMA'), findsOneWidget);
    expect(find.text('Aturan cuti tahunan'), findsOneWidget);
    expect(find.text('+1 lampiran lainnya'), findsOneWidget);
    expect(find.byIcon(Icons.more_horiz_rounded), findsOneWidget);

    await tester.tap(find.byIcon(Icons.more_horiz_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Edit Dokumen'), findsOneWidget);
    expect(find.text('Hapus Dokumen'), findsOneWidget);

    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    await tester.tap(find.text('SOP Cuti'));
    await tester.pump();
    expect(tapped, isTrue);
  });

  testWidgets('detail regulasi menampilkan deskripsi dan lampiran', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: DetailCompanyRegulationScreen(doc: doc),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Detail Regulasi'), findsOneWidget);
    expect(find.text('REG-001'), findsOneWidget);
    expect(find.text('SOP Cuti'), findsOneWidget);
    expect(find.text('Aturan cuti tahunan'), findsOneWidget);
    expect(find.text('LAMPIRAN DOKUMEN (2)'), findsOneWidget);
    expect(find.byType(LampiranPreview), findsNWidgets(2));
    expect(find.byIcon(Icons.download_rounded), findsOneWidget);
    expect(find.byIcon(Icons.fullscreen_rounded), findsOneWidget);
    expect(find.byIcon(Icons.share_outlined), findsNWidgets(2));
  });
}
