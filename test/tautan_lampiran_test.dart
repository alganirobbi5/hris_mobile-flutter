import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hris_mobile/config/api_config.dart';
import 'package:hris_mobile/services/employee_request.dart';
import 'package:hris_mobile/utils/attachment_launcher.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final String asal = ApiConfig.lampiranProxyUrl('storage/slip_gaji/a.pdf');

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('lampiran dibuka lewat tautan sementara dari server', () async {
    final String? hasil = await tautanLampiranSementara(
      asal,
      client: MockClient((http.Request request) async {
        expect(request.url.path, endsWith('/lampiran_tautan.php'));
        expect(jsonDecode(request.body), <String, dynamic>{
          'path': 'storage/slip_gaji/a.pdf',
        });
        return http.Response(
          jsonEncode(<String, dynamic>{
            'success': true,
            'data': <String, dynamic>{
              'path': 'storage/slip_gaji/a.pdf',
              'exp': 99,
              'sig': 'abc',
            },
          }),
          200,
        );
      }),
    );
    final Uri uri = Uri.parse(hasil!);
    expect(uri.path, endsWith('/lampiran_file.php'));
    expect(uri.queryParameters, <String, String>{
      'path': 'storage/slip_gaji/a.pdf',
      'exp': '99',
      'sig': 'abc',
    });
  });

  test('lampiran milik orang lain tidak dibuka', () async {
    final String? hasil = await tautanLampiranSementara(
      asal,
      client: MockClient(
        (_) async => http.Response(
          jsonEncode(<String, dynamic>{'success': false, 'message': 'x'}),
          403,
        ),
      ),
    );
    expect(hasil, isNull);
  });

  test('server lama tanpa endpoint tautan tetap memakai alamat biasa', () async {
    final String? hasil = await tautanLampiranSementara(
      asal,
      client: MockClient((_) async => http.Response('Not Found', 404)),
    );
    expect(hasil, asal);
  });

  test('lampiran lama di folder uploads juga lewat pemeriksaan akses', () {
    expect(
      EmployeeRequest.resolveServerFileUrl(
        'https://hris.deswaintegragroup.id/HRM/uploads/performance/a.pdf',
      ),
      ApiConfig.lampiranProxyUrl('uploads/performance/a.pdf'),
    );
  });
}
