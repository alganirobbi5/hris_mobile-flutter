import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hris_mobile/screens/splash_after_login_screen.dart';
import 'package:hris_mobile/services/app_session.dart';
import 'package:hris_mobile/services/profile_avatar_store.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// PNG 1x1 yang sah.
const String _foto =
    'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'user_id': 7,
      'api_token': 'token-uji',
      'nama_lengkap': 'Laras Ayu Pratiwi',
    });
    await AppSession.clear();
    SharedPreferences.setMockInitialValues(<String, Object>{
      'user_id': 7,
      'api_token': 'token-uji',
      'nama_lengkap': 'Laras Ayu Pratiwi',
    });
    await AppSession.restore(await SharedPreferences.getInstance());
  });

  Widget layar(http.Client client) => MaterialApp(
        home: SplashAfterLoginScreen(
          httpClient: client,
          tujuan: (_) => const Text('BERANDA'),
        ),
      );

  http.Client server(String avatar) => MockClient((http.Request r) async {
        if (r.url.path.endsWith('profil.php')) {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'status': 'success',
              'data': <String, dynamic>{
                'jabatan': 'Staff Marketing',
                'avatar': avatar,
              },
            }),
            200,
          );
        }
        return http.Response('{}', 404);
      });

  /// Menunggu decode gambar sungguhan lalu menggambar ulang.
  Future<void> tunggu(WidgetTester tester) async {
    for (int i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 40)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('kartu memakai foto profil dan jabatan dari server', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(layar(server(_foto)));
    await tunggu(tester);

    expect(find.text('Laras Pratiwi'), findsOneWidget);
    expect(find.text('Staff Marketing'), findsOneWidget);
    expect(find.bySemanticsLabel('Foto profil'), findsOneWidget);
    // Foto ikut tersimpan untuk halaman lain.
    expect(await ProfileAvatarStore.loadImage(7), _foto);

    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('BERANDA'), findsOneWidget);
  });

  testWidgets('tanpa foto kartu menampilkan inisial', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(layar(server('')));
    await tunggu(tester);

    expect(find.text('LP'), findsOneWidget);
    expect(find.bySemanticsLabel('Foto profil'), findsNothing);
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('server macet tetap masuk ke beranda dalam 4,5 detik', (
    WidgetTester tester,
  ) async {
    final http.Client macet = MockClient(
      (_) => Completer<http.Response>().future,
    );
    await tester.pumpWidget(layar(macet));
    await tester.pump(const Duration(milliseconds: 3850));
    expect(find.text('Kartu disetujui, silakan masuk'), findsNothing);
    await tester.pump(const Duration(milliseconds: 60));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('BERANDA'), findsOneWidget);
    // Menghabiskan batas waktu request yang masih menggantung.
    await tester.pump(const Duration(minutes: 1));
  });

  testWidgets('kartu tidak meluber di layar kecil dan mendatar', (
    WidgetTester tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final Size ukuran in const <Size>[
      Size(320, 568),
      Size(800, 360),
      Size(1280, 800),
    ]) {
      tester.view.physicalSize = ukuran;
      await tester.pumpWidget(
        KeyedSubtree(key: ValueKey<Size>(ukuran), child: layar(server(''))),
      );
      await tester.pump(const Duration(milliseconds: 1000));
      expect(tester.takeException(), isNull, reason: '$ukuran');
    }
    await tester.pumpWidget(const SizedBox());
  });
}
