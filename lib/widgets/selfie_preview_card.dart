import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import '../utils/platform_file_io.dart' as platform_file;
import 'selfie_fullscreen_viewer.dart';

class SelfiePreviewCard extends StatefulWidget {
  const SelfiePreviewCard({
    super.key,
    required this.sudahMasuk,
    required this.sudahPulang,
    required this.jamMasuk,
    required this.jamPulang,
    required this.lokalMasuk,
    required this.lokalPulang,
    required this.urlMasuk,
    required this.urlPulang,
    required this.headers,
    required this.koordinat,
    this.sudahKedua = false,
    this.jamKedua = '--:--',
    this.lokalKedua,
    this.urlKedua,
    this.bytesMasuk,
    this.bytesPulang,
    this.bytesKedua,
  });

  final bool sudahMasuk;
  final bool sudahPulang;
  final bool sudahKedua;
  final String jamMasuk;
  final String jamPulang;
  final String jamKedua;
  final String? lokalMasuk;
  final String? lokalPulang;
  final String? lokalKedua;
  final Uint8List? bytesMasuk;
  final Uint8List? bytesPulang;
  final Uint8List? bytesKedua;
  final String? urlMasuk;
  final String? urlPulang;
  final String? urlKedua;
  final Map<String, String> headers;
  final String koordinat;

  @override
  State<SelfiePreviewCard> createState() => _SelfiePreviewCardState();
}

class _SelfiePreviewCardState extends State<SelfiePreviewCard> {
  String _mode = 'masuk';

  @override
  void initState() {
    super.initState();
    _mode = widget.sudahPulang
        ? 'pulang'
        : widget.sudahKedua
            ? 'kedua'
            : 'masuk';
  }

  @override
  void didUpdateWidget(covariant SelfiePreviewCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.sudahPulang && !oldWidget.sudahPulang) {
      setState(() => _mode = 'pulang');
    } else if (widget.sudahKedua && !oldWidget.sudahKedua && _mode == 'masuk') {
      setState(() => _mode = 'kedua');
    }
  }

  static const LinearGradient _latar = LinearGradient(
    colors: <Color>[Color(0xFF23213A), Color(0xFF3A3560)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  bool _adaFoto(String? lokal, String? url, Uint8List? bytes) {
    if (bytes != null && bytes.isNotEmpty) return true;
    if (url != null && url.trim().isNotEmpty) return true;
    if (!kIsWeb && lokal != null && lokal.isNotEmpty) {
      return platform_file.fileExistsSync(lokal);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final bool masukAda = widget.sudahMasuk;
    final bool pulangAda = widget.sudahPulang;
    final bool keduaAda = widget.sudahKedua;

    if (!masukAda && !pulangAda && !keduaAda) return _buildKosong();

    final String modeAktif = _mode == 'pulang' && pulangAda
        ? 'pulang'
        : _mode == 'kedua' && keduaAda
            ? 'kedua'
            : 'masuk';
    final String? lokal = switch (modeAktif) {
      'pulang' => widget.lokalPulang,
      'kedua' => widget.lokalKedua,
      _ => widget.lokalMasuk,
    };
    final Uint8List? bytes = switch (modeAktif) {
      'pulang' => widget.bytesPulang,
      'kedua' => widget.bytesKedua,
      _ => widget.bytesMasuk,
    };
    final String? url = switch (modeAktif) {
      'pulang' => widget.urlPulang,
      'kedua' => widget.urlKedua,
      _ => widget.urlMasuk,
    };
    final String jam = switch (modeAktif) {
      'pulang' => widget.jamPulang,
      'kedua' => widget.jamKedua,
      _ => widget.jamMasuk,
    };
    final String label = switch (modeAktif) {
      'pulang' => 'Absen Pulang',
      'kedua' => 'Absen Kedua',
      _ => 'Absen Masuk',
    };
    final String judulFoto = switch (modeAktif) {
      'pulang' => 'Foto Absen Pulang',
      'kedua' => 'Foto Absen Kedua',
      _ => 'Foto Absen Masuk',
    };
    final bool fotoAktifAda = _adaFoto(lokal, url, bytes);

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool sempit = constraints.maxWidth < 360;
        final Widget? toggle = (pulangAda || keduaAda)
            ? _buildToggle(pulangAda: pulangAda, keduaAda: keduaAda)
            : null;
        return SizedBox(
          height: 180,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: Stack(
              fit: StackFit.expand,
              children: [
                const DecoratedBox(decoration: BoxDecoration(gradient: _latar)),
                Positioned.fill(
                  child: GestureDetector(
                    onTap: fotoAktifAda
                        ? () => SelfieFullScreenViewer.show(
                              context,
                              title: judulFoto,
                              subtitle: jam,
                              localPath: lokal,
                              networkUrl: url,
                              headers: widget.headers,
                              bytes: bytes,
                            )
                        : null,
                    child: _buildGambar(lokal, url, bytes),
                  ),
                ),
                if (fotoAktifAda)
                  const Positioned(
                    right: 12,
                    bottom: 12,
                    child: Icon(
                      Icons.zoom_out_map_rounded,
                      size: 18,
                      color: Colors.white70,
                    ),
                  ),
                if (sempit)
                  Positioned(
                    top: 12,
                    left: 12,
                    right: 12,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        _buildBadge(
                          '$label • $jam',
                          maxWidth: constraints.maxWidth - 24,
                        ),
                        if (toggle != null) ...<Widget>[
                          const SizedBox(height: 8),
                          toggle,
                        ],
                      ],
                    ),
                  )
                else ...[
                  Positioned(
                    top: 12,
                    left: 12,
                    child: _buildBadge('$label • $jam'),
                  ),
                  if (toggle != null)
                    Positioned(top: 12, right: 12, child: toggle),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildGambar(String? lokal, String? url, Uint8List? bytes) {
    if (bytes != null && bytes.isNotEmpty) {
      return Image.memory(
        bytes,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
      );
    }

    final String? alamat = url?.trim();
    final String secure = ApiConfig.secureWebUrl(alamat);
    if (secure.isNotEmpty) {
      if (kIsWeb) {
        return _SelfieJaringan(
          url: secure,
          headers: widget.headers,
          fallback: _buildFotoLokal(lokal),
        );
      }
      return Image.network(
        secure,
        headers: widget.headers,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        loadingBuilder: (BuildContext context, Widget child, Object? progress) {
          if (progress == null) return child;
          return const Center(
            child: CircularProgressIndicator(color: Colors.white),
          );
        },
        errorBuilder: (BuildContext context, Object error, StackTrace? stack) {
          return _buildFotoLokal(lokal);
        },
      );
    }

    return _buildFotoLokal(lokal);
  }

  Widget _buildFotoLokal(String? lokal) {
    if (!kIsWeb && lokal != null && lokal.isNotEmpty) {
      final Widget? image = platform_file.fileImage(
        lokal,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
      );
      if (image != null && platform_file.fileExistsSync(lokal)) {
        return image;
      }
    }
    return _buildTercatat();
  }

  Widget _buildTercatat() {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(Icons.check_circle_rounded, size: 46, color: Color(0xFF66D19E)),
          SizedBox(height: 10),
          Text(
            'Absensi tercatat',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildKosong() {
    return SizedBox(
      height: 180,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          fit: StackFit.expand,
          children: [
            const DecoratedBox(decoration: BoxDecoration(gradient: _latar)),
            const Positioned(
              top: 12,
              left: 12,
              child: Icon(
                Icons.camera_front_rounded,
                size: 18,
                color: Colors.white,
              ),
            ),
            const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    Icons.camera_front_rounded,
                    size: 54,
                    color: Colors.white,
                  ),
                  SizedBox(height: 14),
                  Text(
                    'Belum ada foto selfie hari ini',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                  SizedBox(height: 6),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 24),
                    child: Text(
                      'Tekan tombol di bawah untuk mengambil foto absen masuk',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: Colors.white70,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBadge(String teks, {double? maxWidth}) {
    final Widget badge = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black54,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        teks,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: Colors.white,
        ),
      ),
    );
    if (maxWidth == null) return badge;
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: badge,
    );
  }

  Widget _buildToggle({required bool pulangAda, required bool keduaAda}) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: Colors.black54,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _togglePill('Masuk', 'masuk'),
          if (keduaAda) _togglePill('Kedua', 'kedua'),
          if (pulangAda) _togglePill('Pulang', 'pulang'),
        ],
      ),
    );
  }

  Widget _togglePill(String label, String mode) {
    final bool aktif = _mode == mode;
    return GestureDetector(
      onTap: () => setState(() => _mode = mode),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: aktif ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            color: aktif ? const Color(0xFF23213A) : Colors.white,
          ),
        ),
      ),
    );
  }
}

class _SelfieJaringan extends StatefulWidget {
  const _SelfieJaringan({
    required this.url,
    required this.headers,
    required this.fallback,
  });

  final String url;
  final Map<String, String> headers;
  final Widget fallback;

  @override
  State<_SelfieJaringan> createState() => _SelfieJaringanState();
}

class _SelfieJaringanState extends State<_SelfieJaringan> {
  Uint8List? _bytes;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _muat();
  }

  Future<void> _muat() async {
    try {
      final http.Response response = await http
          .get(Uri.parse(widget.url), headers: widget.headers)
          .timeout(const Duration(seconds: 8));
      if (response.statusCode == 200 && response.bodyBytes.isNotEmpty) {
        if (!mounted) return;
        setState(() {
          _bytes = response.bodyBytes;
          _loading = false;
        });
        return;
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_bytes != null && _bytes!.isNotEmpty) {
      return Image.memory(
        _bytes!,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
      );
    }
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(color: Colors.white),
      );
    }
    return widget.fallback;
  }
}
