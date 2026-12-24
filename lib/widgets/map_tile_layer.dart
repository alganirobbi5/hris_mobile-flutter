import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import '../services/app_session.dart';
import '../theme/app_theme.dart';
import 'osm_map_preview.dart';

/// Gambar dasar peta. Memakai Google Maps bila API key sudah dipasang di
/// server, selain itu OpenStreetMap. Keduanya berproyeksi Web Mercator,
/// sehingga titik dan batas di atasnya tetap di koordinat yang sama.
class MapTileLayer extends StatefulWidget {
  const MapTileLayer({
    super.key,
    required this.zoom,
    required this.asal,
    required this.ukuran,
    this.client,
  });

  final int zoom;

  /// Piksel dunia pada sudut kiri atas peta.
  final Offset asal;
  final Size ukuran;
  final http.Client? client;

  @override
  State<MapTileLayer> createState() => _MapTileLayerState();
}

class _MapTileLayerState extends State<MapTileLayer> {
  /// Null selama server belum menjawab, agar gambar peta tidak berganti sumber.
  bool? _google;
  String _hakCipta = '';
  Map<String, String> _header = const <String, String>{};
  int _permintaan = 0;

  @override
  void initState() {
    super.initState();
    _periksaGoogle();
  }

  @override
  void didUpdateWidget(MapTileLayer old) {
    super.didUpdateWidget(old);
    final bool berubah = old.zoom != widget.zoom ||
        old.asal != widget.asal ||
        old.ukuran != widget.ukuran;
    if (berubah && _google != false) _periksaGoogle();
  }

  double _lintang(double y) {
    final double n =
        math.pi * (1 - 2 * y / (OsmMapPreview.tileSize * (1 << widget.zoom)));
    return math.atan((math.exp(n) - math.exp(-n)) / 2) * 180 / math.pi;
  }

  double _bujur(double x) =>
      (x / (OsmMapPreview.tileSize * (1 << widget.zoom)) * 360 - 180)
          .clamp(-180, 180)
          .toDouble();

  Future<void> _periksaGoogle() async {
    final int nomor = ++_permintaan;
    final http.Client client = widget.client ?? http.Client();
    final Rect area = widget.asal & widget.ukuran;
    final Uri uri = ApiConfig.uri('peta_google.php').replace(
      queryParameters: <String, String>{
        'zoom': '${widget.zoom}',
        'north': _lintang(area.top).toStringAsFixed(6),
        'south': _lintang(area.bottom).toStringAsFixed(6),
        'east': _bujur(area.right).toStringAsFixed(6),
        'west': _bujur(area.left).toStringAsFixed(6),
      },
    );
    bool google = false;
    String hakCipta = '';
    Map<String, String> header = const <String, String>{};
    try {
      final String? token = await AppSession.resolveToken();
      header = ApiConfig.fileHeaders(token);
      final http.Response response = await client
          .get(uri, headers: ApiConfig.authHeaders(token))
          .timeout(ApiConfig.requestTimeout);
      final dynamic json =
          response.statusCode == 200 ? jsonDecode(response.body) : null;
      final dynamic data = json is Map<String, dynamic> ? json['data'] : null;
      if (data is Map<String, dynamic> && data['aktif'] == true) {
        google = true;
        hakCipta = (data['copyright'] ?? '').toString();
      }
    } catch (_) {
      // Server lama atau tidak terjangkau: tetap memakai OpenStreetMap.
    } finally {
      if (widget.client == null) client.close();
    }
    if (!mounted || nomor != _permintaan) return;
    setState(() {
      _google = google;
      _hakCipta = hakCipta;
      _header = header;
    });
  }

  void _kembaliKeOsm() {
    if (_google != true) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _google != true) return;
      _permintaan++;
      setState(() => _google = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final bool? google = _google;
    if (google == null) return const SizedBox.expand();
    return Stack(
      children: <Widget>[
        ..._ubin(google),
        Positioned(
          left: 8,
          right: 64,
          top: 6,
          child: Text(
            google ? 'Google Maps  $_hakCipta' : '© OpenStreetMap',
            style: const TextStyle(
              fontSize: 10,
              color: AppColors.textPrimary,
              backgroundColor: Color(0xB3FFFFFF),
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _ubin(bool google) {
    const double sisi = OsmMapPreview.tileSize;
    final int z = widget.zoom;
    final Offset asal = widget.asal;
    final int jumlah = 1 << z;
    return <Widget>[
      for (int x = (asal.dx / sisi).floor();
          x * sisi < asal.dx + widget.ukuran.width;
          x++)
        for (int y = math.max(0, (asal.dy / sisi).floor());
            y < jumlah && y * sisi < asal.dy + widget.ukuran.height;
            y++)
          Positioned(
            key: ValueKey<String>('$google/$z/$x/$y'),
            left: x * sisi - asal.dx,
            top: y * sisi - asal.dy,
            child: Image.network(
              google
                  ? ApiConfig.uri('peta_google.php?z=$z&x=${x % jumlah}&y=$y')
                      .toString()
                  : 'https://tile.openstreetmap.org/$z/${x % jumlah}/$y.png',
              headers: google
                  ? _header
                  : const <String, String>{
                      'User-Agent': OsmMapPreview.userAgent,
                    },
              width: sisi,
              height: sisi,
              fit: BoxFit.fill,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) {
                if (google) _kembaliKeOsm();
                return const SizedBox(width: sisi, height: sisi);
              },
            ),
          ),
    ];
  }
}
