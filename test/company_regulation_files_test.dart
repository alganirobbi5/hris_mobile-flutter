import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hris_mobile/widgets/company_regulation_files.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets('menampilkan dokumen regulasi sebagai file', (
    WidgetTester tester,
  ) async {
    final http.Client client = MockClient((http.Request request) async {
      return http.Response(
        jsonEncode(<String, dynamic>{
          'data': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 1,
              'judul': 'Peraturan Perusahaan',
              'document_number': 'REG-001',
              'created_at': '2026-01-02 10:00:00',
              'attachments': <Map<String, dynamic>>[
                <String, dynamic>{
                  'namaFile': 'aturan.pdf',
                  'mime': 'application/pdf',
                  'url': 'storage/regulasi/aturan.pdf',
                },
              ],
            },
          ],
        }),
        200,
      );
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: CompanyRegulationFiles(client: client)),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Company Regulation'), findsOneWidget);
    expect(find.text('Peraturan Perusahaan'), findsOneWidget);
    expect(find.text('PDF'), findsOneWidget);
    expect(find.text('Lihat semua'), findsOneWidget);
  });
}
