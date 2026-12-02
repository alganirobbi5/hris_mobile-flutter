import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:video_player/video_player.dart';

import '../models/lampiran_pengumuman.dart';
import '../theme/app_theme.dart';

class LampiranPreview extends StatelessWidget {
  const LampiranPreview({
    super.key,
    required this.lampiran,
    this.compact = false,
    this.allowPlayback = false,
    this.height,
    this.showShare = false,
    this.shareText,
  });

  final LampiranPengumuman lampiran;
  final bool compact;
  final bool allowPlayback;
  final double? height;
  final bool showShare;
  final String? shareText;

  static String namaAman(String nama) {
    final String aman = nama.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    return aman.isEmpty ? 'lampiran' : aman;
  }

  static Future<File?> simpanSementara(LampiranPengumuman lampiran) async {
    Uint8List? bytes = lampiran.decodeBytes();
    if (bytes == null) {
      final String? url = lampiran.resolvedUrl();
      if (url == null) return null;
      try {
        final http.Response resp = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 30));
        if (resp.statusCode >= 200 && resp.statusCode < 300) bytes = resp.bodyBytes;
      } catch (_) {}
    }
    if (bytes == null) return null;
    final Directory dir = await getTemporaryDirectory();
    final String nama =
        'hris_${DateTime.now().microsecondsSinceEpoch}_${namaAman(lampiran.namaFile)}';
    final File file = File('${dir.path}/$nama');
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  static Future<void> bagikan(
    LampiranPengumuman lampiran, {
    String? text,
  }) async {
    try {
      final File? file = await simpanSementara(lampiran);
      if (file == null) return;
      await SharePlus.instance.share(
        ShareParams(files: <XFile>[XFile(file.path)], text: text),
      );
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final double tinggi = height ?? (compact ? 90 : 160);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (lampiran.isImage)
          _buildGambar(tinggi)
        else if (lampiran.isVideo && allowPlayback)
          _VideoPreview(lampiran: lampiran, height: tinggi)
        else
          _buildIkonVideoAtauFile(),
        const SizedBox(height: 6),
        Row(
          children: [
            Icon(
              lampiran.isVideo
                  ? Icons.video_file_outlined
                  : Icons.insert_drive_file_outlined,
              size: compact ? 14 : 15,
              color: AppColors.textSecondary,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                lampiran.namaFile,
                maxLines: compact ? 1 : 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: compact ? 11 : 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            if (showShare)
              IconButton(
                onPressed: () => bagikan(lampiran, text: shareText),
                icon: const Icon(Icons.share_outlined, size: 18),
                color: AppColors.primary,
                tooltip: 'Buka / Bagikan Lampiran',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(
                  minWidth: 32,
                  minHeight: 32,
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildGambar(double tinggi) {
    final Uint8List? bytes = lampiran.decodeBytes();
    final String? url = bytes == null ? lampiran.resolvedUrl() : null;
    final Widget fallback = Container(
      height: tinggi,
      alignment: Alignment.center,
      color: Colors.grey.shade200,
      child: const Text('Pratinjau tidak tersedia'),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(compact ? 10 : 12),
      child: bytes != null
          ? Image.memory(
              bytes,
              height: tinggi,
              width: double.infinity,
              fit: compact ? BoxFit.cover : BoxFit.contain,
              errorBuilder: (_, _, _) => fallback,
            )
          : (url != null
              ? Image.network(
                  url,
                  height: tinggi,
                  width: double.infinity,
                  fit: compact ? BoxFit.cover : BoxFit.contain,
                  cacheWidth: 900,
                  loadingBuilder: (BuildContext context, Widget child,
                      ImageChunkEvent? loadingProgress) {
                    if (loadingProgress == null) return child;
                    return Container(
                      height: tinggi,
                      alignment: Alignment.center,
                      color: Colors.grey.shade100,
                      child: const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    );
                  },
                  errorBuilder: (_, _, _) => fallback,
                )
              : fallback),
    );
  }

  Widget _buildIkonVideoAtauFile() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            lampiran.isVideo
                ? Icons.video_camera_front_outlined
                : Icons.insert_drive_file_rounded,
            size: compact ? 18 : 22,
            color: AppColors.primary,
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              lampiran.isVideo ? 'Video: ${lampiran.namaFile}' : lampiran.namaFile,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: AppColors.primary),
            ),
          ),
        ],
      ),
    );
  }
}

class _VideoPreview extends StatefulWidget {
  const _VideoPreview({required this.lampiran, required this.height});

  final LampiranPengumuman lampiran;
  final double height;

  @override
  State<_VideoPreview> createState() => _VideoPreviewState();
}

class _VideoPreviewState extends State<_VideoPreview> {
  VideoPlayerController? _controller;
  File? _file;
  bool _gagal = false;

  @override
  void initState() {
    super.initState();
    _siapkan();
  }

  Future<void> _siapkan() async {
    try {
      final File? file = await LampiranPreview.simpanSementara(widget.lampiran);
      if (file == null) {
        if (mounted) setState(() => _gagal = true);
        return;
      }
      final VideoPlayerController controller = VideoPlayerController.file(file);
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        try {
          await file.delete();
        } catch (_) {}
        return;
      }
      controller.setLooping(true);
      setState(() {
        _file = file;
        _controller = controller;
      });
      await controller.play();
    } catch (_) {
      if (mounted) setState(() => _gagal = true);
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    final File? file = _file;
    if (file != null) {
      try {
        file.deleteSync();
      } catch (_) {}
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_gagal || _controller == null) {
      return Container(
        height: widget.height,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.grey.shade200,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Text('Pratinjau video tidak tersedia'),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: AspectRatio(
        aspectRatio: _controller!.value.aspectRatio == 0
            ? 16 / 9
            : _controller!.value.aspectRatio,
        child: Stack(
          alignment: Alignment.center,
          children: [
            VideoPlayer(_controller!),
            ValueListenableBuilder<VideoPlayerValue>(
              valueListenable: _controller!,
              builder: (_, VideoPlayerValue value, _) {
                if (value.isPlaying) return const SizedBox.shrink();
                return Container(
                  color: Colors.black26,
                  child: IconButton(
                    onPressed: () => _controller!.play(),
                    icon: const Icon(Icons.play_circle_fill, size: 48),
                    color: Colors.white,
                    tooltip: 'Putar video',
                  ),
                );
              },
            ),
            Positioned(
              right: 8,
              bottom: 4,
              child: ValueListenableBuilder<VideoPlayerValue>(
                valueListenable: _controller!,
                builder: (_, VideoPlayerValue value, _) => IconButton(
                  onPressed: () {
                    if (value.isPlaying) {
                      _controller!.pause();
                    } else {
                      _controller!.play();
                    }
                  },
                  icon: Icon(
                    value.isPlaying ? Icons.pause_circle : Icons.play_circle,
                    color: Colors.white,
                  ),
                  tooltip: value.isPlaying ? 'Jeda' : 'Putar',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

