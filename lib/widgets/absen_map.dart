import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/location_service.dart';
import '../theme/app_theme.dart';
import 'osm_map_preview.dart';

/// Titik GPS pengguna pada peta absen.
class AbsenMapPosisi {
  const AbsenMapPosisi(this.latitude, this.longitude, this.akurasiMeter);

  final double latitude;
  final double longitude;
  final double akurasiMeter;
}

/// Proyeksi Web Mercator, proyeksi yang sama dengan Google Maps.
class AbsenMapProyeksi {
  const AbsenMapProyeksi({
    required this.zoom,
    required this.asal,
  });

  static const double _radiusBumi = 6371000;
  static const int zoomMaksimal = 18;

  final int zoom;

  /// Piksel dunia pada sudut kiri atas peta.
  final Offset asal;

  static Offset pikselDunia(double lat, double lng, int zoom) => Offset(
        OsmMapPreview.tileX(lng, zoom) * OsmMapPreview.tileSize,
        OsmMapPreview.tileY(lat, zoom) * OsmMapPreview.tileSize,
      );

  static double pikselPerMeter(double lat, int zoom) =>
      OsmMapPreview.tileSize *
      math.pow(2, zoom) /
      (2 * math.pi * _radiusBumi * math.cos(lat * math.pi / 180));

  /// Memilih zoom terdekat yang masih memuat posisi dan seluruh batas [fokus].
  factory AbsenMapProyeksi.muat({
    required Size ukuran,
    required EdgeInsets ruang,
    AbsenMapPosisi? posisi,
    LocationItem? fokus,
  }) {
    final Rect area = ruang.deflateRect(Offset.zero & ukuran);
    Rect batas = Rect.zero;
    int zoom = fokus == null ? 17 : zoomMaksimal;
    for (; zoom >= 2; zoom--) {
      final List<Rect> kotak = <Rect>[
        if (posisi != null)
          Rect.fromCircle(
            center: pikselDunia(posisi.latitude, posisi.longitude, zoom),
            radius: 12,
          ),
        if (fokus != null)
          Rect.fromCircle(
            center: pikselDunia(
              double.parse(fokus.latitude),
              double.parse(fokus.longitude),
              zoom,
            ),
            radius: math.max(
              24,
              fokus.radiusMeter *
                  pikselPerMeter(double.parse(fokus.latitude), zoom),
            ),
          ),
      ];
      batas = kotak.reduce((Rect a, Rect b) => a.expandToInclude(b));
      if (batas.width <= area.width && batas.height <= area.height) break;
    }
    return AbsenMapProyeksi(
      zoom: math.max(zoom, 2),
      asal: batas.center - area.center,
    );
  }

  Offset titik(double lat, double lng) => pikselDunia(lat, lng, zoom) - asal;
}

/// Peta halaman absen: posisi GPS dan batas radius lokasi yang diizinkan.
class AbsenMap extends StatelessWidget {
  const AbsenMap({
    super.key,
    required this.height,
    required this.ruang,
    this.posisi,
    this.lokasi = const <LocationItem>[],
    this.fokus,
    this.diDalamArea = false,
  });

  final double height;

  /// Tepi peta yang tertutup tombol, status, atau panel bawah.
  final EdgeInsets ruang;
  final AbsenMapPosisi? posisi;
  final List<LocationItem> lokasi;
  final LocationItem? fokus;
  final bool diDalamArea;

  @override
  Widget build(BuildContext context) {
    if (posisi == null && fokus == null) {
      return Container(
        height: height,
        width: double.infinity,
        color: AppColors.primary.withValues(alpha: 0.08),
        padding: ruang,
        alignment: Alignment.center,
        child: Icon(
          Icons.map_outlined,
          size: 64,
          color: AppColors.primary.withValues(alpha: 0.35),
        ),
      );
    }
    return SizedBox(
      height: height,
      width: double.infinity,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final Size ukuran = Size(constraints.maxWidth, height);
          final AbsenMapProyeksi proyeksi = AbsenMapProyeksi.muat(
            ukuran: ukuran,
            ruang: ruang,
            posisi: posisi,
            fokus: fokus,
          );
          final Offset? titikFokus = fokus == null
              ? null
              : proyeksi.titik(
                  double.parse(fokus!.latitude),
                  double.parse(fokus!.longitude),
                );
          return ClipRect(
            child: ColoredBox(
              color: AppColors.field,
              child: Stack(
                children: <Widget>[
                  ..._ubin(proyeksi, ukuran),
                  Positioned.fill(
                    child: CustomPaint(
                      key: const ValueKey<String>('batas-lokasi-absen'),
                      painter: _BatasPainter(
                        proyeksi: proyeksi,
                        posisi: posisi,
                        lokasi: lokasi,
                        warna: diDalamArea || posisi == null
                            ? AppColors.primary
                            : AppColors.danger,
                      ),
                    ),
                  ),
                  if (titikFokus != null)
                    Positioned(
                      left: titikFokus.dx - 19,
                      top: titikFokus.dy - 38,
                      child: const Icon(
                        Icons.location_on_rounded,
                        size: 38,
                        color: AppColors.primary,
                        shadows: <Shadow>[
                          Shadow(color: Colors.white, blurRadius: 6),
                        ],
                      ),
                    ),
                  const Positioned(
                    left: 8,
                    top: 6,
                    child: Text(
                      '© OpenStreetMap',
                      style: TextStyle(
                        fontSize: 10,
                        color: AppColors.textPrimary,
                        backgroundColor: Color(0xB3FFFFFF),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  List<Widget> _ubin(AbsenMapProyeksi p, Size ukuran) {
    const double sisi = OsmMapPreview.tileSize;
    final int jumlah = 1 << p.zoom;
    return <Widget>[
      for (int x = (p.asal.dx / sisi).floor();
          x * sisi < p.asal.dx + ukuran.width;
          x++)
        for (int y = math.max(0, (p.asal.dy / sisi).floor());
            y < jumlah && y * sisi < p.asal.dy + ukuran.height;
            y++)
          Positioned(
            key: ValueKey<String>('${p.zoom}/$x/$y'),
            left: x * sisi - p.asal.dx,
            top: y * sisi - p.asal.dy,
            child: Image.network(
              'https://tile.openstreetmap.org/${p.zoom}/${x % jumlah}/$y.png',
              headers: const <String, String>{
                'User-Agent': OsmMapPreview.userAgent,
              },
              width: sisi,
              height: sisi,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) =>
                  const SizedBox(width: sisi, height: sisi),
            ),
          ),
    ];
  }
}

class _BatasPainter extends CustomPainter {
  const _BatasPainter({
    required this.proyeksi,
    required this.posisi,
    required this.lokasi,
    required this.warna,
  });

  final AbsenMapProyeksi proyeksi;
  final AbsenMapPosisi? posisi;
  final List<LocationItem> lokasi;
  final Color warna;

  @override
  void paint(Canvas canvas, Size size) {
    for (final LocationItem l in lokasi) {
      final double lat = double.parse(l.latitude);
      final Offset pusat = proyeksi.titik(lat, double.parse(l.longitude));
      final double radius = l.radiusMeter *
          AbsenMapProyeksi.pikselPerMeter(lat, proyeksi.zoom);
      canvas.drawCircle(
        pusat,
        radius,
        Paint()..color = warna.withValues(alpha: 0.14),
      );
      canvas.drawCircle(
        pusat,
        radius,
        Paint()
          ..color = warna
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
    }
    final AbsenMapPosisi? p = posisi;
    if (p == null) return;
    final Offset saya = proyeksi.titik(p.latitude, p.longitude);
    canvas.drawCircle(
      saya,
      math.max(
        16,
        p.akurasiMeter *
            AbsenMapProyeksi.pikselPerMeter(p.latitude, proyeksi.zoom),
      ),
      Paint()..color = AppColors.blue.withValues(alpha: 0.18),
    );
    canvas.drawCircle(saya, 10, Paint()..color = Colors.white);
    canvas.drawCircle(saya, 7, Paint()..color = AppColors.blue);
  }

  @override
  bool shouldRepaint(_BatasPainter old) =>
      old.proyeksi.zoom != proyeksi.zoom ||
      old.proyeksi.asal != proyeksi.asal ||
      old.posisi != posisi ||
      old.lokasi != lokasi ||
      old.warna != warna;
}
