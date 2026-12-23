import 'dart:math' as math;
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'app_toast.dart';

/// Membuka kamera absen buatan aplikasi (bukan kamera bawaan HP).
Future<Uint8List?> ambilFotoAbsen(BuildContext context) {
  return Navigator.of(context).push<Uint8List>(
    MaterialPageRoute<Uint8List>(
      fullscreenDialog: true,
      builder: (_) => const AbsenCameraScreen(),
    ),
  );
}

class AbsenCameraScreen extends StatefulWidget {
  const AbsenCameraScreen({super.key});

  @override
  State<AbsenCameraScreen> createState() => _AbsenCameraScreenState();
}

class _AbsenCameraScreenState extends State<AbsenCameraScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _scan;
  CameraController? _controller;
  bool _siap = false;
  bool _mengambil = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _scan = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat();
    _inisialisasi();
  }

  Future<void> _inisialisasi() async {
    try {
      final List<CameraDescription> kamera = await availableCameras();
      if (kamera.isEmpty) {
        throw StateError('Kamera tidak ditemukan');
      }
      final CameraDescription depan = kamera.firstWhere(
        (CameraDescription c) =>
            c.lensDirection == CameraLensDirection.front,
        orElse: () => kamera.first,
      );
      final CameraController controller = CameraController(
        depan,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _controller = controller;
        _siap = true;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Kamera tidak dapat dibuka. $e');
    }
  }

  Future<void> _ambilFoto() async {
    final CameraController? controller = _controller;
    if (controller == null || _mengambil) return;
    setState(() => _mengambil = true);
    try {
      final XFile file = await controller.takePicture();
      final Uint8List bytes = await file.readAsBytes();
      if (!mounted) return;
      Navigator.of(context).pop(bytes);
    } catch (_) {
      if (!mounted) return;
      setState(() => _mengambil = false);
      AppToast.error('Gagal mengambil foto. Coba lagi.');
    }
  }

  @override
  void dispose() {
    _scan.dispose();
    _controller?.dispose();
    super.dispose();
  }

  Widget _preview() {
    final CameraController? controller = _controller;
    if (controller == null || !_siap) return const SizedBox.shrink();
    return Center(
      child: AspectRatio(
        aspectRatio: controller.value.aspectRatio,
        child: CameraPreview(controller),
      ),
    );
  }

  Widget _errorView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(Icons.no_photography_outlined,
                color: Colors.white70, size: 42),
            const SizedBox(height: 12),
            Text(
              _error ?? 'Kamera tidak tersedia.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(null),
              child: const Text('Tutup'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: <Widget>[
            Positioned.fill(
              child: _error != null ? _errorView() : _preview(),
            ),
            if (_error == null)
              Positioned.fill(
                child: AnimatedBuilder(
                  animation: _scan,
                  builder: (BuildContext context, Widget? _) {
                    return CustomPaint(
                      painter: _FaceScanPainter(progress: _scan.value),
                    );
                  },
                ),
              ),
            Positioned(
              top: 8,
              left: 8,
              child: IconButton(
                onPressed: () => Navigator.of(context).pop(null),
                icon: const Icon(Icons.close_rounded),
                color: Colors.white,
                tooltip: 'Tutup kamera',
              ),
            ),
            Positioned(
              top: 16,
              left: 56,
              right: 56,
              child: Column(
                children: <Widget>[
                  const Text(
                    'Ambil Foto Absen',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Posisikan wajah di dalam garis',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.8),
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ),
            if (_error == null)
              Positioned(
                left: 0,
                right: 0,
                bottom: 28,
                child: Column(
                  children: <Widget>[
                    Semantics(
                      button: true,
                      label: 'Ambil foto absen',
                      child: GestureDetector(
                        onTap: _siap && !_mengambil ? _ambilFoto : null,
                        child: Container(
                          width: 72,
                          height: 72,
                          padding: const EdgeInsets.all(5),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 3),
                          ),
                          child: Container(
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white,
                            ),
                            child: _mengambil
                                ? const Padding(
                                    padding: EdgeInsets.all(16),
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.5,
                                    ),
                                  )
                                : Icon(
                                    Icons.camera_alt_rounded,
                                    color: AppColors.primary,
                                    size: 30,
                                  ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _siap ? 'Ketuk untuk mengambil foto' : 'Menyiapkan kamera...',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 11,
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
}

/// Overlay panduan wajah (oval) dengan garis scan beranimasi.
class _FaceScanPainter extends CustomPainter {
  _FaceScanPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final double lebar = math.min(size.width * 0.72, 320);
    final Rect wajah = Rect.fromCenter(
      center: Offset(size.width / 2, size.height * 0.42),
      width: lebar,
      height: lebar * 1.28,
    );
    final Path lubang = Path()..addOval(wajah);
    final Path latar = Path()..addRect(Offset.zero & size);
    final Path gelap = Path.combine(PathOperation.difference, latar, lubang);
    canvas.drawPath(
      gelap,
      Paint()..color = Colors.black.withValues(alpha: 0.5),
    );
    canvas.drawPath(
      lubang,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = Colors.white.withValues(alpha: 0.9),
    );

    final double y = wajah.top + wajah.height * progress;
    canvas.save();
    canvas.clipPath(lubang);
    final Paint garis = Paint()
      ..shader = LinearGradient(
        colors: <Color>[
          Colors.transparent,
          AppColors.primary.withValues(alpha: 0.9),
          Colors.transparent,
        ],
      ).createShader(Rect.fromLTWH(wajah.left, y - 3, wajah.width, 6));
    canvas.drawRect(
      Rect.fromLTWH(wajah.left, y - 3, wajah.width, 6),
      garis,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_FaceScanPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
