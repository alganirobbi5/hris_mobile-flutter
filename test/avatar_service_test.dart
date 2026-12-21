import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hris_mobile/services/app_session.dart';
import 'package:hris_mobile/services/avatar_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppSession.clear();
    AppSession.token = 'token-avatar';
  });

  test('upload mengirim employee_id, username, dan file avatar', () async {
    http.Request? terkirim;
    final http.Client client = MockClient((http.Request request) async {
      terkirim = request;
      return http.Response(
        jsonEncode(<String, dynamic>{
          'status': 'success',
          'message': 'Avatar berhasil disimpan',
          'avatar': 'storage/profil/avatar.jpg',
        }),
        200,
      );
    });

    final String avatar = await AvatarService.upload(
      employeeId: 7,
      username: 'andi.hr',
      bytes: <int>[1, 2, 3],
      filename: 'foto.png',
      mimeType: 'image/png',
      client: client,
    );

    expect(avatar, 'storage/profil/avatar.jpg');
    expect(terkirim!.method, 'POST');
    expect(terkirim!.url.path, endsWith('/upload_avatar.php'));
    expect(
      terkirim!.headers['content-type'],
      startsWith('multipart/form-data'),
    );

    final String body = latin1.decode(terkirim!.bodyBytes);
    expect(body, contains('name="employee_id"'));
    expect(body, contains('7'));
    expect(body, contains('name="username"'));
    expect(body, contains('andi.hr'));
    expect(body, contains('name="avatar"; filename="foto.png"'));
  });

  test('upload meneruskan pesan penolakan server', () async {
    final http.Client client = MockClient((http.Request request) async {
      return http.Response(
        jsonEncode(<String, dynamic>{
          'status': 'error',
          'message': 'File avatar tidak ditemukan',
        }),
        400,
      );
    });

    await expectLater(
      AvatarService.upload(
        employeeId: 7,
        username: 'andi.hr',
        bytes: <int>[1],
        client: client,
      ),
      throwsA(
        isA<AvatarServiceException>().having(
          (AvatarServiceException e) => e.message,
          'message',
          'File avatar tidak ditemukan',
        ),
      ),
    );
  });
}
