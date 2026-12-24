import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hris_mobile/services/app_session.dart';
import 'package:hris_mobile/services/resign_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppSession.clear();
    AppSession.token = 'token-resign';
  });

  test('fetch membaca log pengajuan dan ringkasan pending', () async {
    final http.Client client = MockClient((http.Request request) async {
      expect(request.url.path, endsWith('/resign_requests.php'));
      expect(request.url.queryParameters['scope'], 'me');
      return http.Response(
        jsonEncode(<String, dynamic>{
          'success': true,
          'message': 'OK',
          'data': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 3,
              'employee_id': 7,
              'user_id': 17,
              'nama_lengkap': 'Andi Pratama',
              'username': 'andi',
              'department_name': 'IT',
              'reason': 'Pindah kota',
              'resign_date': '2026-12-31',
              'status': 'pending',
            },
            <String, dynamic>{
              'id': 2,
              'employee_id': 8,
              'nama_lengkap': 'Budi',
              'status': 'approved',
            },
          ],
          'summary': <String, dynamic>{'total': 2, 'pending': 1},
        }),
        200,
      );
    });

    final ResignListResult result =
        await ResignService.fetch(client: client, onlyMine: true);

    expect(result.items, hasLength(2));
    expect(result.pending, 1);
    expect(result.items.first.namaTampil, 'Andi Pratama');
    expect(result.items.first.isPending, isTrue);
    expect(result.items.first.statusLabel, 'Menunggu HR');
    expect(result.items.last.isApproved, isTrue);
  });

  test('create mengirim alasan dan periode resign', () async {
    Map<String, dynamic>? body;
    final http.Client client = MockClient((http.Request request) async {
      body = jsonDecode(request.body) as Map<String, dynamic>;
      return http.Response(
        jsonEncode(<String, dynamic>{'success': true}),
        200,
      );
    });

    await ResignService.create(
      reason: 'Alasan pribadi',
      resignStartDate: '2026-12-01',
      resignDate: '2026-12-31',
      client: client,
    );

    expect(body!['action'], 'create');
    expect(body!['reason'], 'Alasan pribadi');
    expect(body!['resign_start_date'], '2026-12-01');
    expect(body!['resign_date'], '2026-12-31');
    expect(body!.containsKey('employee_id'), isFalse);
  });

  test('create dengan lampiran memakai multipart dan employee_id HR', () async {
    http.Request? terkirim;
    final http.Client client = MockClient((http.Request request) async {
      terkirim = request;
      return http.Response(
        jsonEncode(<String, dynamic>{'success': true}),
        200,
      );
    });

    await ResignService.create(
      reason: 'Data resign lama',
      resignStartDate: '2025-01-01',
      resignDate: '2025-01-31',
      employeeId: 7,
      attachmentBytes: <int>[1, 2, 3],
      attachmentName: 'surat.pdf',
      attachmentMime: 'application/pdf',
      client: client,
    );

    expect(terkirim!.method, 'POST');
    expect(
      terkirim!.headers['content-type'],
      startsWith('multipart/form-data'),
    );
    final String body = latin1.decode(terkirim!.bodyBytes);
    expect(body, contains('name="action"'));
    expect(body, contains('create'));
    expect(body, contains('name="resign_start_date"'));
    expect(body, contains('2025-01-01'));
    expect(body, contains('name="resign_date"'));
    expect(body, contains('2025-01-31'));
    expect(body, contains('name="employee_id"'));
    expect(body, contains('name="attachment"; filename="surat.pdf"'));
  });

  test('leaderReview mengirim keputusan tahap leader', () async {
    Map<String, dynamic>? body;
    final http.Client client = MockClient((http.Request request) async {
      body = jsonDecode(request.body) as Map<String, dynamic>;
      return http.Response(
        jsonEncode(<String, dynamic>{'success': true}),
        200,
      );
    });

    await ResignService.leaderReview(
      id: 5,
      approve: true,
      client: client,
    );

    expect(body!['action'], 'leader_review');
    expect(body!['id'], 5);
    expect(body!['status'], 'pending');
  });

  test('status pending_leader menampilkan periode dan lampiran', () {
    final ResignRequest item = ResignRequest.fromJson(<String, dynamic>{
      'id': 9,
      'status': 'pending_leader',
      'resign_start_date': '2026-12-01',
      'resign_date': '2026-12-31',
      'attachment': 'storage/resign/surat.pdf',
      'attachment_name': 'surat.pdf',
      'leader_note': 'Sudah dicek',
    });

    expect(item.isPendingLeader, isTrue);
    expect(item.isPending, isTrue);
    expect(item.statusLabel, 'Menunggu Head/Atasan Divisi');
    expect(item.periodeLabel, '2026-12-01 s/d 2026-12-31');
    expect(item.hasAttachment, isTrue);
    expect(item.attachmentLabel, 'surat.pdf');
    expect(item.leaderNote, 'Sudah dicek');
  });

  test('review mengirim keputusan dan catatan HR', () async {
    Map<String, dynamic>? body;
    final http.Client client = MockClient((http.Request request) async {
      body = jsonDecode(request.body) as Map<String, dynamic>;
      return http.Response(
        jsonEncode(<String, dynamic>{'success': true}),
        200,
      );
    });

    await ResignService.review(
      id: 3,
      approve: false,
      note: 'Tanggal belum sesuai',
      client: client,
    );

    expect(body!['action'], 'review');
    expect(body!['id'], 3);
    expect(body!['status'], 'rejected');
    expect(body!['note'], 'Tanggal belum sesuai');
  });

  test('pesan penolakan server diteruskan', () async {
    final http.Client client = MockClient((http.Request request) async {
      return http.Response(
        jsonEncode(<String, dynamic>{
          'success': false,
          'message': 'Masih ada pengajuan resign yang menunggu persetujuan HR',
        }),
        409,
      );
    });

    expect(
      () => ResignService.create(
        reason: 'Alasan pribadi',
        resignDate: '2026-12-31',
        client: client,
      ),
      throwsA(
        predicate(
          (Object e) => e.toString().contains('menunggu persetujuan HR'),
        ),
      ),
    );
  });
}
