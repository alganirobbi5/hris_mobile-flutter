import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hris_mobile/services/app_session.dart';
import 'package:hris_mobile/services/hr_ticket_service.dart';
import 'package:hris_mobile/services/room_chat_service.dart';
import 'package:hris_mobile/services/riwayat_cuti_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    AppSession.companyId = null;
  });

  test('Riwayat Semua meminta data seluruh karyawan', () async {
    Uri? diminta;
    await RiwayatCutiService.fetchPaged(
      client: MockClient((http.Request request) async {
        diminta = request.url;
        return http.Response(
          jsonEncode(<String, dynamic>{'success': true, 'data': <dynamic>[]}),
          200,
        );
      }),
    );
    expect(diminta?.queryParameters['scope'], 'all');
  });

  test('lampiran chat dengan balasan status ok dianggap terkirim', () async {
    final ChatMessage pesan = await RoomChatService.sendMessageWithAttachments(
      '7',
      'berkas',
      <HrTicketUpload>[
        HrTicketUpload(name: 'a.png', mime: 'image/png', bytes: <int>[1]),
      ],
      client: MockClient((http.Request request) async {
        return http.Response(
          jsonEncode(<String, dynamic>{
            'success': true,
            'status': 'ok',
            'data': <String, dynamic>{'id': 9, 'message': 'berkas'},
          }),
          200,
        );
      }),
    );
    expect(pesan.id, 9);
  });
}
