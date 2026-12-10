import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hris_mobile/services/app_session.dart';
import 'package:hris_mobile/services/company_option_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    AppSession.token = 'token-test';
  });

  test('tambah opsi mengirim label dan option_group ke server', () async {
    Map<String, dynamic>? terkirim;
    final http.Client client = MockClient((http.Request request) async {
      terkirim = jsonDecode(request.body) as Map<String, dynamic>;
      return http.Response(
        jsonEncode(<String, dynamic>{'success': true}),
        200,
      );
    });

    await CompanyOptionService.add(
      group: CompanyOptionService.requestTypesGroup,
      value: 'Kategori Baru',
      client: client,
    );

    expect(terkirim, isNotNull);
    expect(terkirim!['action'], 'add');
    expect(terkirim!['label'], 'Kategori Baru');
    expect(
      terkirim!['option_group'],
      CompanyOptionService.requestTypesGroup,
    );
  });

  test('hapus opsi mengirim label dan option_group ke server', () async {
    Map<String, dynamic>? terkirim;
    final http.Client client = MockClient((http.Request request) async {
      terkirim = jsonDecode(request.body) as Map<String, dynamic>;
      return http.Response(
        jsonEncode(<String, dynamic>{'success': true}),
        200,
      );
    });

    await CompanyOptionService.delete(
      group: CompanyOptionService.leaveCategoriesGroup,
      value: 'Cuti Tahunan',
      client: client,
    );

    expect(terkirim, isNotNull);
    expect(terkirim!['action'], 'delete');
    expect(terkirim!['label'], 'Cuti Tahunan');
    expect(
      terkirim!['option_group'],
      CompanyOptionService.leaveCategoriesGroup,
    );
  });
}
