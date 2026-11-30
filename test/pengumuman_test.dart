import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hris_mobile/screens/pengumuman_screen.dart';
import 'package:hris_mobile/screens/tambah_pengumuman_screen.dart';
import 'package:hris_mobile/services/app_session.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    await initializeDateFormatting('id_ID', null);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppSession.clear();
  });

  testWidgets('nomor pengumuman tampil pada kartu dan detail', (
    WidgetTester tester,
  ) async {
    final http.Client client = MockClient((http.Request request) async {
      return http.Response(
        jsonEncode(<String, dynamic>{
          'data': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 1,
              'judul': 'Libur Nasional',
              'isi': 'Perusahaan libur pada tanggal tersebut.',
              'tanggal': '2026-11-30',
              'announcement_number': '001/HRD/XI/2026',
            },
          ],
        }),
        200,
      );
    });

    await tester.pumpWidget(
      MaterialApp(home: PengumumanScreen(httpClient: client)),
    );
    await tester.pumpAndSettle();

    expect(find.text('NO. 001/HRD/XI/2026'), findsOneWidget);

    await tester.tap(find.text('Libur Nasional'));
    await tester.pumpAndSettle();

    expect(find.text('Detail Pengumuman'), findsOneWidget);
    expect(find.text('NO. 001/HRD/XI/2026'), findsOneWidget);
  });

  testWidgets('form buat pengumuman menjelaskan nomor otomatis', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: TambahPengumumanScreen()));
    await tester.pumpAndSettle();

    expect(
      find.text('Nomor pengumuman digenerate otomatis oleh sistem.'),
      findsOneWidget,
    );
  });
}
