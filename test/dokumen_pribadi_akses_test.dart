import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hris_mobile/screens/dokumen_karyawan_screen.dart';
import 'package:hris_mobile/services/employee_document_service.dart';
import 'package:hris_mobile/widgets/personal_documents_card.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _dokumen({
  required int id,
  required int employeeId,
  required String employeeName,
  required String fileName,
}) {
  return <String, dynamic>{
    'id': id,
    'employee_id': employeeId,
    'employee_name': employeeName,
    'employee_username': 'user$employeeId',
    'judul': fileName,
    'file_name': fileName,
    'file_path': 'storage/dokumen_pribadi/$fileName',
    'mime': 'application/pdf',
    'size': 2048,
    'created_at': '2026-12-23 10:00:00',
  };
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('fetch semua=1 meminta seluruh dokumen dan membaca nama karyawan', () async {
    Uri? requested;
    final http.Client client = MockClient((http.Request request) async {
      requested = request.url;
      return http.Response(
        jsonEncode(<String, dynamic>{
          'success': true,
          'data': <Map<String, dynamic>>[
            _dokumen(
              id: 7,
              employeeId: 3,
              employeeName: 'MUJI SAPARI',
              fileName: 'cv-muji.pdf',
            ),
          ],
        }),
        200,
      );
    });

    final List<EmployeeDocument> docs =
        await EmployeeDocumentService.fetch(semua: true, client: client);

    expect(requested?.queryParameters['semua'], '1');
    expect(requested?.queryParameters.containsKey('employee_id'), isFalse);
    expect(docs, hasLength(1));
    expect(docs.first.namaKaryawan, 'MUJI SAPARI');
    expect(docs.first.namaTampil, 'cv-muji.pdf');
  });

  testWidgets('karyawan dapat mengunggah dan menghapus dokumen pribadinya', (
    WidgetTester tester,
  ) async {
    final http.Client client = MockClient((http.Request request) async {
      return http.Response(
        jsonEncode(<String, dynamic>{
          'success': true,
          'data': <Map<String, dynamic>>[
            _dokumen(
              id: 1,
              employeeId: 5,
              employeeName: 'MUJI SAPARI',
              fileName: 'cv.pdf',
            ),
          ],
        }),
        200,
      );
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: PersonalDocumentsCard(client: client)),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Dokumen Pribadi'), findsOneWidget);
    expect(find.text('cv.pdf'), findsOneWidget);
    expect(find.text('Unggah Dokumen'), findsOneWidget);
    expect(find.byTooltip('Hapus dokumen'), findsOneWidget);
    expect(find.textContaining('Dapat dilihat HR'), findsNothing);
  });

  testWidgets('mode readOnly menyembunyikan unggah dan hapus dokumen', (
    WidgetTester tester,
  ) async {
    final http.Client client = MockClient((http.Request request) async {
      return http.Response(
        jsonEncode(<String, dynamic>{
          'success': true,
          'data': <Map<String, dynamic>>[
            _dokumen(
              id: 2,
              employeeId: 9,
              employeeName: 'MUJI SAPARI',
              fileName: 'ijazah.pdf',
            ),
          ],
        }),
        200,
      );
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PersonalDocumentsCard(
            employeeId: 9,
            readOnly: true,
            client: client,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('ijazah.pdf'), findsOneWidget);
    expect(
      find.textContaining('HR hanya dapat melihat, tidak mengubah.'),
      findsOneWidget,
    );
    expect(find.text('Unggah Dokumen'), findsNothing);
    expect(find.byTooltip('Hapus dokumen'), findsNothing);
    expect(find.byIcon(Icons.visibility_outlined), findsOneWidget);
  });

  testWidgets('halaman HR menampilkan dokumen semua karyawan secara read-only', (
    WidgetTester tester,
  ) async {
    final http.Client client = MockClient((http.Request request) async {
      expect(request.url.queryParameters['semua'], '1');
      return http.Response(
        jsonEncode(<String, dynamic>{
          'success': true,
          'data': <Map<String, dynamic>>[
            _dokumen(
              id: 1,
              employeeId: 3,
              employeeName: 'MUJI SAPARI',
              fileName: 'cv-muji.pdf',
            ),
            _dokumen(
              id: 2,
              employeeId: 4,
              employeeName: 'RINA WULANDARI',
              fileName: 'ijazah-rina.pdf',
            ),
          ],
        }),
        200,
      );
    });

    await tester.pumpWidget(
      MaterialApp(home: DokumenKaryawanScreen(client: client)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Dokumen Karyawan'), findsOneWidget);
    expect(find.text('MUJI SAPARI'), findsOneWidget);
    expect(find.text('cv-muji.pdf'), findsOneWidget);
    expect(find.text('RINA WULANDARI'), findsOneWidget);
    expect(find.text('ijazah-rina.pdf'), findsOneWidget);
    expect(find.text('Unggah Dokumen'), findsNothing);
    expect(find.byTooltip('Hapus dokumen'), findsNothing);

    await tester.enterText(
      find.byType(TextField),
      'rina',
    );
    await tester.pump();
    expect(find.text('RINA WULANDARI'), findsOneWidget);
    expect(find.text('MUJI SAPARI'), findsNothing);
  });

  testWidgets('dokumen dengan ekstensi apa pun tetap ditampilkan', (
    WidgetTester tester,
  ) async {
    final http.Client client = MockClient((http.Request request) async {
      return http.Response(
        jsonEncode(<String, dynamic>{
          'success': true,
          'data': <Map<String, dynamic>>[
            _dokumen(
              id: 5,
              employeeId: 5,
              employeeName: 'MUJI SAPARI',
              fileName: 'arsip.zip',
            ),
            _dokumen(
              id: 6,
              employeeId: 5,
              employeeName: 'MUJI SAPARI',
              fileName: 'desain.psd',
            ),
          ],
        }),
        200,
      );
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: PersonalDocumentsCard(client: client)),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('arsip.zip'), findsOneWidget);
    expect(find.text('desain.psd'), findsOneWidget);
    expect(find.text('Unggah Dokumen'), findsOneWidget);
  });
}
