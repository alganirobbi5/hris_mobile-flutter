import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:hris_mobile/services/absen_error_message.dart';
import 'package:hris_mobile/services/absen_location_service.dart';
import 'package:hris_mobile/services/app_session.dart';
import 'package:hris_mobile/services/employee_request.dart';
import 'package:hris_mobile/services/location_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppSession.clear();
  });

  test('pengambilan posisi absen memakai akurasi GPS terbaik', () {
    expect(AbsenLocationService.locationSettings.accuracy,
        LocationAccuracy.best);
  });

  test('posisi absen selalu diambil ulang lewat provider tanpa cache', () async {
    final List<Position> positions = <Position>[
      _posisi(-6.2, 106.8, 12),
      _posisi(-6.201, 106.801, 8),
    ];
    int calls = 0;
    Future<Position> provider() async => positions[calls++];

    final Position first =
        await AbsenLocationService.ambilPosisiTerbaru(provider: provider);
    final Position second =
        await AbsenLocationService.ambilPosisiTerbaru(provider: provider);

    expect(calls, 2);
    expect(first.latitude, -6.2);
    expect(second.latitude, -6.201);
    expect(second.accuracy, 8);
  });

  test('lokasi terdekat dipilih dari semua titik kantor dengan buffer akurasi',
      () {
    final List<LocationItem> locations = <LocationItem>[
      const LocationItem(
        id: 1,
        name: 'Kantor Pusat',
        latitude: '-6.200000',
        longitude: '106.800000',
        radiusMeter: 50,
      ),
      const LocationItem(
        id: 2,
        name: 'Cabang Selatan',
        latitude: '-6.202000',
        longitude: '106.802000',
        radiusMeter: 50,
      ),
    ];
    const double latitude = -6.201900;
    const double longitude = 106.802000;

    final AbsenLocationInfo? info = AbsenLocationService.lokasiTerdekat(
      latitude: latitude,
      longitude: longitude,
      accuracyMeter: 20,
      locations: locations,
    );

    expect(info, isNotNull);
    expect(info!.location.id, 2);
    expect(info.location.name, 'Cabang Selatan');
    expect(info.distanceMeter, lessThan(info.location.radiusMeter + 20));

    final AbsenLocationInfo dalamBuffer = AbsenLocationService.lokasiTerdekat(
      latitude: -6.200800,
      longitude: 106.800000,
      accuracyMeter: 80,
      locations: <LocationItem>[locations.first],
    )!;
    final AbsenLocationInfo diLuarBuffer = AbsenLocationService.lokasiTerdekat(
      latitude: -6.200800,
      longitude: 106.800000,
      accuracyMeter: 20,
      locations: <LocationItem>[locations.first],
    )!;

    expect(dalamBuffer.distanceMeter, greaterThan(50));
    expect(dalamBuffer.withinRadius, isTrue);
    expect(diLuarBuffer.withinRadius, isFalse);
  });

  test('daftar lokasi kantor dimuat dari server dengan company_id', () async {
    AppSession.companyId = 17;
    final http.Client client = MockClient((http.Request request) async {
      expect(request.url.path, endsWith('/get_lokasi.php'));
      expect(request.url.queryParameters['company_id'], '17');
      return http.Response(
        jsonEncode(<String, dynamic>{
          'locations': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 1,
              'nama_lokasi': 'Kantor Pusat',
              'latitude': '-6.2',
              'longitude': '106.8',
              'radius_meter': 50,
            },
          ],
        }),
        200,
      );
    });

    final List<LocationItem> locations =
        await AbsenLocationService.muatLokasiKantor(client: client);

    expect(locations.single.name, 'Kantor Pusat');
    expect(locations.single.radiusMeter, 50);
  });

  test('pesan penolakan server ditampilkan utuh tanpa dipotong', () {
    const String serverMessage =
        'Anda berada 137 m dari lokasi Kantor Pusat. Jarak maksimal 50 m.';
    final String body = jsonEncode(<String, dynamic>{
      'success': false,
      'message': serverMessage,
    });

    expect(
      pesanGagalAbsen(body, statusCode: 422),
      serverMessage,
    );

    final String nested = jsonEncode(<String, dynamic>{
      'data': <String, dynamic>{'message': serverMessage},
    });
    expect(pesanGagalAbsen(nested, statusCode: 422), serverMessage);

    final String errors = jsonEncode(<String, dynamic>{
      'errors': <String>[serverMessage, 'Lokasi terdekat: Cabang Selatan'],
    });
    expect(
      pesanGagalAbsen(errors, statusCode: 422),
      '$serverMessage\nLokasi terdekat: Cabang Selatan',
    );
  });

  test('payload absen mengirim koordinat dan gps_accuracy dari posisi terbaru',
      () {
    final Position position = _posisi(-6.252707, 106.777752, 14.25);

    final Map<String, dynamic> masuk = EmployeeRequest.absenMasuk(
      employeeId: 42,
      latitude: position.latitude,
      longitude: position.longitude,
      tanggalLokal: '2026-11-30',
      waktuLokal: '08:02:17',
      accuracy: position.accuracy,
    );
    final Map<String, dynamic> pulang = EmployeeRequest.absenPulangAdmin(
      latitude: position.latitude,
      longitude: position.longitude,
      tanggalLokal: '2026-11-30',
      waktuLokal: '2026-11-30 17:02:17',
      accuracy: position.accuracy,
    );

    expect(masuk['latitude'], '-6.252707');
    expect(masuk['longitude'], '106.777752');
    expect(masuk['gps_accuracy'], '14.25');
    expect(pulang['latitude'], '-6.252707');
    expect(pulang['longitude'], '106.777752');
    expect(pulang['gps_accuracy'], '14.25');
  });
}

Position _posisi(double latitude, double longitude, double accuracy) {
  return Position(
    latitude: latitude,
    longitude: longitude,
    accuracy: accuracy,
    altitude: 0,
    altitudeAccuracy: 0,
    heading: 0,
    headingAccuracy: 0,
    speed: 0,
    speedAccuracy: 0,
    timestamp: DateTime(2026, 11, 30, 8),
  );
}
