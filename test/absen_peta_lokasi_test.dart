import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:hris_mobile/screens/absen_screen.dart';
import 'package:hris_mobile/services/absen_location_rule.dart';
import 'package:hris_mobile/services/absen_location_service.dart';
import 'package:hris_mobile/services/app_session.dart';
import 'package:hris_mobile/services/location_service.dart';
import 'package:hris_mobile/widgets/absen_map.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/pump.dart';

const LocationItem _monas = LocationItem(
  id: 1,
  name: 'Kantor Pusat',
  latitude: '-6.1754',
  longitude: '106.8272',
  radiusMeter: 100,
);

Map<String, dynamic> _json(LocationItem l) => <String, dynamic>{
      'id': l.id,
      'nama_lokasi': l.name,
      'latitude': l.latitude,
      'longitude': l.longitude,
      'radius_meter': '${l.radiusMeter}',
    };

Future<void> _buka(
  WidgetTester tester, {
  required String? mode,
  required double latitude,
}) async {
  final http.Client client = MockClient((http.Request request) async {
    if (mode != null && request.url.path.endsWith('/lokasi_absen.php')) {
      return http.Response(
        jsonEncode(<String, dynamic>{
          'data': <String, dynamic>{
            'mode': mode,
            'locations': <dynamic>[if (mode != 'free') _json(_monas)],
          },
        }),
        200,
      );
    }
    return http.Response('', 404);
  });
  await tester.pumpWidget(
    MaterialApp(
      home: AbsenScreen(
        httpClient: client,
        positionProvider: () async => Position(
          latitude: latitude,
          longitude: 106.8272,
          timestamp: DateTime.now(),
          accuracy: 10,
          altitude: 0,
          altitudeAccuracy: 0,
          heading: 0,
          headingAccuracy: 0,
          speed: 0,
          speedAccuracy: 0,
        ),
      ),
    ),
  );
  await pumpHinggaTenang(tester);
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppSession.clear();
  });

  test('titik di tepi radius tepat berada di garis batas pada peta', () {
    // 100 m ke utara dari titik kantor menurut perhitungan jarak server.
    const double latTepi = -6.1754 + 100 / 6371000 * 180 / 3.141592653589793;
    expect(
      AbsenLocationService.jarakMeter(
        latitude: latTepi,
        longitude: 106.8272,
        location: _monas,
      ),
      closeTo(100, 0.01),
    );
    final AbsenMapProyeksi p = AbsenMapProyeksi.muat(
      ukuran: const Size(390, 272),
      ruang: EdgeInsets.zero,
      fokus: _monas,
    );
    final Offset pusat = p.titik(-6.1754, 106.8272);
    final Offset tepi = p.titik(latTepi, 106.8272);
    expect(
      (pusat - tepi).distance,
      closeTo(100 * AbsenMapProyeksi.pikselPerMeter(-6.1754, p.zoom), 0.05),
    );
  });

  test('peta memuat posisi pengguna dan batas kantor sekaligus', () {
    const Rect area = Rect.fromLTRB(60, 24, 330, 190);
    for (final double lat in <double>[-6.1755, -6.19, -6.9]) {
      final AbsenMapProyeksi p = AbsenMapProyeksi.muat(
        ukuran: const Size(390, 272),
        ruang: const EdgeInsets.fromLTRB(60, 24, 60, 82),
        posisi: AbsenMapPosisi(lat, 106.83, 10),
        fokus: _monas,
      );
      expect(area.contains(p.titik(lat, 106.83)), isTrue);
      expect(area.contains(p.titik(-6.1754, 106.8272)), isTrue);
    }
  });

  test('aturan bebas tidak membawa batas dan mode asing ditolak', () {
    final AbsenLocationRule? bebas = AbsenLocationRule.fromJson(
      <String, dynamic>{
        'data': <String, dynamic>{
          'mode': 'free',
          'locations': <dynamic>[_json(_monas)],
        },
      },
    );
    expect(bebas!.bebas, isTrue);
    expect(bebas.locations, isEmpty);
    expect(
      AbsenLocationRule.fromJson(<String, dynamic>{
        'data': <String, dynamic>{'mode': 'lain'},
      }),
      isNull,
    );
  });

  test('format jarak', () {
    expect(formatJarak(24.4), '24 m');
    expect(formatJarak(1250), '1,3 km');
  });

  testWidgets('karyawan terkunci di dalam radius', (WidgetTester tester) async {
    await _buka(tester, mode: 'location', latitude: -6.1756);
    expect(find.text('Di area absen · 22 m'), findsOneWidget);
    expect(find.text('Dikunci di Kantor Pusat'), findsOneWidget);
    expect(tester.widget<AbsenMap>(find.byType(AbsenMap)).lokasi, hasLength(1));
  });

  testWidgets('karyawan terkunci di luar radius', (WidgetTester tester) async {
    await _buka(tester, mode: 'location', latitude: -6.1954);
    expect(find.text('Di luar area absen · 2,2 km'), findsOneWidget);
    expect(
      tester.widget<AbsenMap>(find.byType(AbsenMap)).diDalamArea,
      isFalse,
    );
  });

  testWidgets('karyawan bebas lokasi tidak melihat batas kantor', (
    WidgetTester tester,
  ) async {
    await _buka(tester, mode: 'free', latitude: -6.9);
    expect(find.text('Bebas lokasi'), findsNWidgets(2));
    expect(find.textContaining('Di luar area'), findsNothing);
    final AbsenMap peta = tester.widget<AbsenMap>(find.byType(AbsenMap));
    expect(peta.lokasi, isEmpty);
    expect(peta.posisi!.latitude, -6.9);
  });

  testWidgets('tanpa aturan dari server peta tidak mengarang batas', (
    WidgetTester tester,
  ) async {
    await _buka(tester, mode: null, latitude: -6.1756);
    expect(find.text('Batas lokasi belum termuat'), findsOneWidget);
    expect(tester.widget<AbsenMap>(find.byType(AbsenMap)).lokasi, isEmpty);
  });
}
