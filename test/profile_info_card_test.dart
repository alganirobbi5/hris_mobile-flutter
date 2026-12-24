import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hris_mobile/services/app_session.dart';
import 'package:hris_mobile/widgets/profile_info_card.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/pump.dart';

Future<void> _tampilkan(WidgetTester tester, Map<String, dynamic> data) async {
  tester.view.physicalSize = const Size(320, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final http.Client client = MockClient(
    (_) async => http.Response(
      jsonEncode(<String, dynamic>{'success': true, 'data': data}),
      200,
    ),
  );
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(child: ProfileInfoCard(httpClient: client)),
      ),
    ),
  );
  await pumpHinggaTenang(tester);
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppSession.clear();
    AppSession.token = 'token';
  });

  testWidgets('ringkasan profil muat di layar kecil dengan teks panjang', (
    WidgetTester tester,
  ) async {
    final DateTime kini = DateTime.now();
    await _tampilkan(tester, <String, dynamic>{
      'nama_lengkap': 'Nama Karyawan Yang Sangat Panjang Sekali Untuk Diuji',
      'position_name': 'Koordinator Pengembangan Teknologi dan Informasi',
      'company_name': 'PT Perusahaan Dengan Nama Yang Panjang Sekali',
      'employment_status': 'Tetap',
      'sisa_cuti': '9',
      'join_date': '${kini.year - 2}-01-01',
    });

    expect(tester.takeException(), isNull);
    expect(find.text('Sisa Cuti'), findsOneWidget);
    expect(find.text('Status'), findsOneWidget);
    expect(find.text('Masa Kerja'), findsOneWidget);
    expect(find.textContaining('2 th'), findsOneWidget);
  });

  testWidgets('ringkasan disembunyikan bila datanya tidak ada', (
    WidgetTester tester,
  ) async {
    await _tampilkan(tester, <String, dynamic>{
      'nama_lengkap': 'Budi',
      'join_date': '0000-00-00',
    });

    expect(find.text('Budi'), findsOneWidget);
    expect(find.text('Masa Kerja'), findsNothing);
    expect(find.text('Sisa Cuti'), findsNothing);
    expect(find.text('Status'), findsNothing);
  });
}
