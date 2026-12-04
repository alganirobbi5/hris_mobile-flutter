import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

import 'app_session.dart';
import 'location_service.dart';

typedef AbsenPositionProvider = Future<Position> Function();

class AbsenLocationInfo {
  const AbsenLocationInfo({
    required this.location,
    required this.distanceMeter,
    required this.withinRadius,
  });

  final LocationItem location;
  final double distanceMeter;
  final bool withinRadius;
}

class AbsenLocationService {
  const AbsenLocationService._();

  static const LocationSettings locationSettings = LocationSettings(
    accuracy: LocationAccuracy.best,
  );
  static const double accuracyBufferMeter = 50;

  static Future<Position> ambilPosisiTerbaru({
    AbsenPositionProvider? provider,
  }) async {
    if (provider != null) return provider();
    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      ).timeout(const Duration(seconds: 12));
    } catch (_) {
      if (!kIsWeb) {
        final Position? lastKnown = await Geolocator.getLastKnownPosition()
            .timeout(const Duration(seconds: 6));
        if (lastKnown != null) return lastKnown;
      }
      rethrow;
    }
  }

  static Future<List<LocationItem>> muatLokasiKantor({
    http.Client? client,
  }) async {
    final bool ownsClient = client == null;
    final http.Client httpClient = client ?? http.Client();
    try {
      return await LocationService.getLocations(
        companyId: AppSession.companyId,
        client: httpClient,
      );
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  static double jarakMeter({
    required double latitude,
    required double longitude,
    required LocationItem location,
  }) {
    final double? officeLatitude = double.tryParse(location.latitude.trim());
    final double? officeLongitude = double.tryParse(location.longitude.trim());
    if (officeLatitude == null || officeLongitude == null) {
      return double.infinity;
    }
    return _haversine(
      latitude,
      longitude,
      officeLatitude,
      officeLongitude,
    );
  }

  static AbsenLocationInfo? lokasiTerdekat({
    required double latitude,
    required double longitude,
    required double accuracyMeter,
    required List<LocationItem> locations,
  }) {
    final double buffer = accuracyMeter.isFinite && accuracyMeter > 0
        ? math.min(accuracyMeter, accuracyBufferMeter)
        : 0;
    AbsenLocationInfo? terdekat;
    for (final LocationItem location in locations) {
      final double jarak = jarakMeter(
        latitude: latitude,
        longitude: longitude,
        location: location,
      );
      if (terdekat == null || jarak < terdekat.distanceMeter) {
        terdekat = AbsenLocationInfo(
          location: location,
          distanceMeter: jarak,
          withinRadius: jarak <= location.radiusMeter + buffer,
        );
      }
    }
    return terdekat;
  }

  static double _haversine(
    double latitude1,
    double longitude1,
    double latitude2,
    double longitude2,
  ) {
    const double radiusBumiMeter = 6371000;
    final double phi1 = _rad(latitude1);
    final double phi2 = _rad(latitude2);
    final double deltaPhi = _rad(latitude2 - latitude1);
    final double deltaLambda = _rad(longitude2 - longitude1);
    final double a = math.sin(deltaPhi / 2) * math.sin(deltaPhi / 2) +
        math.cos(phi1) *
            math.cos(phi2) *
            math.sin(deltaLambda / 2) *
            math.sin(deltaLambda / 2);
    return 2 * radiusBumiMeter * math.asin(math.sqrt(a));
  }

  static double _rad(double derajat) => derajat * math.pi / 180;
}
