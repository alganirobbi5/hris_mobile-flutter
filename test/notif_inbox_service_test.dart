import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hris_mobile/services/app_session.dart';
import 'package:hris_mobile/services/notif_inbox_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppSession.clear();
    AppSession.token = 'token-notif';
  });

  test('fetch membaca daftar notifikasi dan jumlah belum dibaca', () async {
    final http.Client client = MockClient((http.Request request) async {
      expect(request.url.path, endsWith('/notifications.php'));
      return http.Response(
        jsonEncode(<String, dynamic>{
          'success': true,
          'data': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 1,
              'title': 'Pengumuman baru',
              'message': 'Ada pengumuman',
              'type': 'announcement',
              'read_at': null,
              'created_at': '2026-12-23 10:00:00',
            },
            <String, dynamic>{
              'id': 2,
              'title': 'Cuti disetujui',
              'type': 'leave_request',
              'read_at': '2026-12-23 11:00:00',
              'created_at': '2026-12-23 09:00:00',
            },
          ],
          'unread': 1,
        }),
        200,
      );
    });

    final NotifInboxResult hasil = await NotifInboxService.fetch(client: client);

    expect(hasil.unread, 1);
    expect(hasil.items, hasLength(2));
    expect(hasil.items.first.fitur, 'pengumuman');
    expect(hasil.items.first.sudahDibaca, isFalse);
    expect(hasil.items.last.fitur, 'cuti');
    expect(hasil.items.last.sudahDibaca, isTrue);
  });

  test('markRead mengirim id dan membaca sisa unread', () async {
    Map<String, dynamic>? body;
    final http.Client client = MockClient((http.Request request) async {
      body = jsonDecode(request.body) as Map<String, dynamic>;
      return http.Response(
        jsonEncode(<String, dynamic>{'success': true, 'unread': 0}),
        200,
      );
    });

    final int unread = await NotifInboxService.markRead(id: 7, client: client);

    expect(body!['action'], 'mark_read');
    expect(body!['id'], 7);
    expect(unread, 0);
  });
}
