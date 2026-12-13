import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hris_mobile/services/app_session.dart';
import 'package:hris_mobile/services/pengumuman_service.dart';
import 'package:hris_mobile/widgets/pengumuman_interaksi_bar.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/pump.dart';

PengumumanItem _item({int likes = 2, int comments = 1, bool liked = false}) {
  return PengumumanItem(
    id: 5,
    judul: 'Pengumuman',
    isi: 'Isi',
    tanggal: '2026-12-10',
    likesCount: likes,
    commentsCount: comments,
    likedByMe: liked,
  );
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'api_token': 'token-test',
    });
    AppSession.token = 'token-test';
    AppSession.role = 'employee';
    AppSession.userId = null;
  });

  test('item pengumuman membaca hitungan like dan komentar', () {
    final PengumumanItem item = PengumumanItem.fromJson(<String, dynamic>{
      'id': 1,
      'judul': 'A',
      'isi': 'B',
      'tanggal': '2026-12-10',
      'likes_count': 4,
      'comments_count': '3',
      'liked_by_me': true,
    });

    expect(item.likesCount, 4);
    expect(item.commentsCount, 3);
    expect(item.likedByMe, isTrue);
  });

  testWidgets('like beranimasi dan memperbarui hitungan', (
    WidgetTester tester,
  ) async {
    final List<String> aksi = <String>[];
    final http.Client client = MockClient((http.Request request) async {
      aksi.add('${request.method} ${request.url.path}');
      return http.Response(
        jsonEncode(<String, dynamic>{
          'success': true,
          'liked': true,
          'likes_count': 3,
        }),
        200,
      );
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PengumumanInteraksiBar(
            item: _item(),
            httpClient: client,
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('2'), findsOneWidget);
    expect(find.byIcon(Icons.favorite_border_rounded), findsOneWidget);

    await tester.tap(find.byIcon(Icons.favorite_border_rounded));
    await tester.pump();
    expect(find.byIcon(Icons.favorite_rounded), findsOneWidget);

    await pumpHinggaTenang(tester);
    expect(find.text('3'), findsOneWidget);
    expect(aksi.single, contains('pengumuman.php'));
  });

  testWidgets('komentar tampil di sheet dan hanya menerima teks', (
    WidgetTester tester,
  ) async {
    final List<Map<String, dynamic>> dikirim = <Map<String, dynamic>>[];
    final http.Client client = MockClient((http.Request request) async {
      if (request.method == 'GET') {
        return http.Response(
          jsonEncode(<String, dynamic>{
            'success': true,
            'data': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 1,
                'nama': 'Andi HR',
                'comment': 'Komentar pertama',
                'created_at': '2026-12-10 08:30:00',
              },
            ],
          }),
          200,
        );
      }
      final Map<String, dynamic> body =
          jsonDecode(request.body) as Map<String, dynamic>;
      dikirim.add(body);
      return http.Response(
        jsonEncode(<String, dynamic>{
          'success': true,
          'data': <String, dynamic>{
            'id': 2,
            'nama': 'Karyawan',
            'comment': body['comment'],
            'created_at': '2026-12-10 09:00:00',
          },
          'comments_count': 2,
        }),
        200,
      );
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: KomentarPengumumanSheet(
            noticeId: 5,
            httpClient: client,
          ),
        ),
      ),
    );
    await pumpHinggaTenang(tester);

    expect(find.text('Komentar pertama'), findsOneWidget);
    expect(find.text('Andi HR'), findsOneWidget);
    expect(find.text('Tulis komentar (teks saja)...'), findsOneWidget);
    expect(find.byIcon(Icons.attach_file), findsNothing);

    await tester.enterText(find.byType(TextField), 'Komentar kedua');
    await tester.tap(find.byTooltip('Kirim komentar'));
    await pumpHinggaTenang(tester);

    expect(dikirim.single['action'], 'comment');
    expect(dikirim.single['comment'], 'Komentar kedua');
    expect(find.text('Komentar kedua'), findsOneWidget);
  });

  testWidgets('komentar sendiri bisa dihapus lewat menu', (
    WidgetTester tester,
  ) async {
    AppSession.userId = 7;
    final List<Map<String, dynamic>> dikirim = <Map<String, dynamic>>[];
    final http.Client client = MockClient((http.Request request) async {
      if (request.method == 'GET') {
        return http.Response(
          jsonEncode(<String, dynamic>{
            'success': true,
            'data': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 1,
                'user_id': 7,
                'nama': 'Saya',
                'comment': 'Komentar saya',
                'created_at': '2026-12-10 08:30:00',
              },
            ],
          }),
          200,
        );
      }
      dikirim.add(jsonDecode(request.body) as Map<String, dynamic>);
      return http.Response(
        jsonEncode(<String, dynamic>{'success': true, 'comments_count': 0}),
        200,
      );
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: KomentarPengumumanSheet(noticeId: 5, httpClient: client),
        ),
      ),
    );
    await pumpHinggaTenang(tester);

    await tester.tap(find.byIcon(Icons.more_horiz_rounded));
    await pumpHinggaTenang(tester);
    await tester.tap(find.text('Hapus'));
    await pumpHinggaTenang(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Hapus'));
    await pumpHinggaTenang(tester);

    expect(dikirim.single['action'], 'delete_comment');
    expect(dikirim.single['comment_id'], 1);
    expect(find.text('Komentar saya'), findsNothing);
  });
}
