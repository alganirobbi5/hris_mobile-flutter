import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hris_mobile/services/app_session.dart';
import 'package:hris_mobile/services/hr_ticket_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppSession.clear();
    AppSession.token = 'token-tiket';
  });

  test('closeTicket mengirim action close ke hr_tickets.php', () async {
    Uri? diminta;
    Map<String, dynamic>? body;
    final http.Client client = MockClient((http.Request request) async {
      diminta = request.url;
      body = jsonDecode(request.body) as Map<String, dynamic>;
      return http.Response(jsonEncode(<String, dynamic>{'success': true}), 200);
    });

    await HrTicketService.closeTicket(5, client: client);

    expect(diminta!.path, endsWith('/hr_tickets.php'));
    expect(body!['action'], 'close');
    expect(body!['ticket_id'], 5);
    expect(body!['id'], 5);
  });

  test('closeTicket meneruskan pesan penolakan server', () async {
    final http.Client client = MockClient((http.Request request) async {
      return http.Response(
        jsonEncode(<String, dynamic>{
          'success': false,
          'message': 'Tiket sudah ditutup. Chat tidak dapat digunakan lagi',
        }),
        422,
      );
    });

    expect(
      () => HrTicketService.closeTicket(5, client: client),
      throwsA(
        predicate(
          (Object e) =>
              e.toString().contains('Tiket sudah ditutup') &&
              !e.toString().contains('SQL'),
        ),
      ),
    );
  });
}
