import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hris_mobile/services/app_session.dart';
import 'package:hris_mobile/widgets/map_tile_layer.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(
      <String, Object>{'role': 'hr', 'auth_token': 'tok', 'company_id': 1},
    );
    AppSession.role = 'hr';
  });

  group('Sumber gambar peta', () {
    Future<List<Uri>> pasang(WidgetTester tester, http.Response jawaban) async {
      final List<Uri> uri = <Uri>[];
      await tester.pumpWidget(
        MaterialApp(
          home: MapTileLayer(
            zoom: 16,
            // Ubin 52215/33894 tepat memuat Monas.
            asal: const Offset(52215 * 256.0, 33894 * 256.0),
            ukuran: const Size(256, 256),
            client: MockClient((http.Request r) async {
              uri.add(r.url);
              return jawaban;
            }),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      return uri;
    }

    String url(WidgetTester tester) =>
        (tester.widget<Image>(find.byType(Image)).image as NetworkImage).url;

    testWidgets('Google dipakai lewat server beserta hak ciptanya', (tester) async {
      final List<Uri> uri = await pasang(
        tester,
        http.Response(
          '{"data":{"aktif":true,"copyright":"Map data 2026"}}',
          200,
        ),
      );
      final Map<String, String> q = uri.single.queryParameters;
      expect(double.parse(q['north']!), greaterThan(-6.1754));
      expect(double.parse(q['south']!), lessThan(-6.1754));
      expect(double.parse(q['west']!), lessThan(106.8272));
      expect(double.parse(q['east']!), greaterThan(106.8272));
      expect(find.text('Google Maps  Map data 2026'), findsOneWidget);
      expect(url(tester), endsWith('peta_google.php?z=16&x=52215&y=33894'));
      final NetworkImage image =
          tester.widget<Image>(find.byType(Image)).image as NetworkImage;
      expect(image.headers?['Authorization'], 'Bearer tok');

      // Gambar gagal (HTTP di test selalu 400): seluruh peta pindah ke OSM.
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump();
      await tester.pump();
      expect(find.text('© OpenStreetMap'), findsOneWidget);
      expect(url(tester), contains('tile.openstreetmap.org/16/52215/33894'));
    });

    for (final (String nama, http.Response jawaban) in <(String, http.Response)>[
      ('belum aktif', http.Response('{"data":{"aktif":false}}', 200)),
      ('server lama', http.Response('Not Found', 404)),
    ]) {
      testWidgets('memakai OpenStreetMap bila $nama', (tester) async {
        await pasang(tester, jawaban);
        expect(find.text('© OpenStreetMap'), findsOneWidget);
        expect(url(tester), contains('tile.openstreetmap.org'));
      });
    }
  });
}
