// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:convert';
import 'dart:html' as html;
import 'dart:typed_data';
import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/app_toast.dart';

int _kameraCounter = 0;

Future<Uint8List?> ambilFotoKameraWeb(BuildContext context) async {
  final NavigatorState navigator = Navigator.of(context, rootNavigator: true);
  html.VideoElement? video;
  html.MediaStream? stream;
  try {
    final dynamic mediaDevices = html.window.navigator.mediaDevices;
    if (mediaDevices == null) {
      throw StateError('Browser tidak mendukung akses kamera');
    }
    stream = await mediaDevices.getUserMedia(<String, dynamic>{
      'video': <String, dynamic>{
        'facingMode': 'user',
        'width': <String, dynamic>{'ideal': 720},
        'height': <String, dynamic>{'ideal': 720},
      },
      'audio': false,
    }) as html.MediaStream;

    final html.VideoElement videoElement = html.VideoElement()
      ..autoplay = true
      ..muted = true;
    videoElement.setAttribute('playsinline', '');
    videoElement.srcObject = stream;
    await videoElement.play();
    video = videoElement;

    final String viewType = 'hris_web_camera_${++_kameraCounter}';
    ui_web.platformViewRegistry.registerViewFactory(
      viewType,
      (int id) => videoElement,
    );

    return await navigator.push<Uint8List>(
      MaterialPageRoute<Uint8List>(
        fullscreenDialog: true,
        barrierDismissible: false,
        builder: (BuildContext ctx) => Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const Text(
                  'Ambil Foto Selfie',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Pastikan wajah terlihat jelas, lalu tekan Ambil Foto.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 14),
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: HtmlElementView(viewType: viewType),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(ctx).pop(null),
                        child: const Text('Batal'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () {
                          final Uint8List? bytes = _ambilDariVideo(videoElement);
                          if (bytes == null || bytes.isEmpty) {
                            ScaffoldMessenger.of(ctx).showSnackBar(
                              const SnackBar(
                                content: Text('Kamera belum siap. Coba lagi.'),
                              ),
                            );
                            return;
                          }
                          Navigator.of(ctx).pop(bytes);
                        },
                        icon: const Icon(Icons.camera_alt_rounded, size: 18),
                        label: const Text('Ambil Foto'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  } catch (_) {
    AppToast.error(
      'Kamera tidak dapat diakses. Izinkan kamera di browser lalu coba lagi.',
    );
    return null;
  } finally {
    stream?.getTracks().forEach((html.MediaStreamTrack track) => track.stop());
    if (video != null) video.srcObject = null;
  }
}

Uint8List? _ambilDariVideo(html.VideoElement video) {
  final int lebar = video.videoWidth;
  final int tinggi = video.videoHeight;
  if (lebar <= 0 || tinggi <= 0) return null;

  const int maksimal = 720;
  final double skala = maksimal / (lebar > tinggi ? lebar : tinggi);
  final double faktor = skala > 1 ? 1 : skala;
  final int outLebar = (lebar * faktor).round();
  final int outTinggi = (tinggi * faktor).round();

  final html.CanvasElement canvas = html.CanvasElement(
    width: outLebar,
    height: outTinggi,
  );
  final html.CanvasRenderingContext2D? context =
      canvas.getContext('2d') as html.CanvasRenderingContext2D?;
  if (context == null) return null;

  context.translate(outLebar, 0);
  context.scale(-1, 1);
  context.drawImageScaled(video, 0, 0, outLebar, outTinggi);

  final String dataUrl = canvas.toDataUrl('image/jpeg', 0.7);
  final int koma = dataUrl.indexOf(',');
  if (koma < 0) return null;
  try {
    return Uint8List.fromList(base64Decode(dataUrl.substring(koma + 1)));
  } catch (_) {
    return null;
  }
}
