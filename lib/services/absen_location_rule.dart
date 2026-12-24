import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import 'absen_location_service.dart';
import 'app_session.dart';
import 'location_service.dart';

/// Cara server memeriksa lokasi absen seorang karyawan.
enum AbsenLocationMode {
  /// Dikunci HR ke satu lokasi.
  terkunci,

  /// Boleh absen di semua lokasi kantor perusahaan.
  perusahaan,

  /// Bebas absen di mana saja, mis. marketing.
  bebas,
}

/// Aturan lokasi absen dari server. Peta memakai data ini agar batas yang
/// digambar sama dengan batas yang dipakai saat absen dikirim.
class AbsenLocationRule {
  const AbsenLocationRule({required this.mode, required this.locations});

  final AbsenLocationMode mode;
  final List<LocationItem> locations;

  bool get bebas => mode == AbsenLocationMode.bebas;

  static AbsenLocationRule? fromJson(dynamic json) {
    final dynamic data = json is Map<String, dynamic> ? json['data'] : null;
    if (data is! Map<String, dynamic>) return null;
    final AbsenLocationMode? mode = switch (data['mode']) {
      'location' => AbsenLocationMode.terkunci,
      'company' => AbsenLocationMode.perusahaan,
      'free' => AbsenLocationMode.bebas,
      _ => null,
    };
    if (mode == null) return null;
    final dynamic raw = data['locations'];
    return AbsenLocationRule(
      mode: mode,
      locations: raw is List && mode != AbsenLocationMode.bebas
          ? raw
              .whereType<Map<String, dynamic>>()
              .map(LocationItem.fromJson)
              .where((LocationItem l) =>
                  double.tryParse(l.latitude) != null &&
                  double.tryParse(l.longitude) != null)
              .toList()
          : const <LocationItem>[],
    );
  }

  /// Null bila server belum mendukung atau tidak terjangkau, sehingga peta
  /// tidak menampilkan batas yang belum tentu benar.
  static Future<AbsenLocationRule?> muat(http.Client client) async {
    try {
      final String? token = await AppSession.resolveToken();
      final http.Response response = await client
          .get(
            ApiConfig.uri('lokasi_absen.php'),
            headers: ApiConfig.authHeaders(token),
          )
          .timeout(ApiConfig.requestTimeout);
      if (response.statusCode != 200) return null;
      return fromJson(jsonDecode(response.body));
    } catch (_) {
      return null;
    }
  }

  AbsenLocationInfo? terdekat({
    required double latitude,
    required double longitude,
    required double accuracyMeter,
  }) =>
      AbsenLocationService.lokasiTerdekat(
        latitude: latitude,
        longitude: longitude,
        accuracyMeter: accuracyMeter,
        locations: locations,
      );
}

String formatJarak(double meter) => meter < 1000
    ? '${meter.round()} m'
    : '${(meter / 1000).toStringAsFixed(meter < 10000 ? 1 : 0).replaceAll('.', ',')} km';
