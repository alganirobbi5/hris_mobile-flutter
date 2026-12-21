import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:video_player/video_player.dart';

import 'lampiran_preview_io.dart'
    if (dart.library.html) 'lampiran_preview_web.dart'
    as impl;

import '../config/api_config.dart';
import '../models/lampiran_pengumuman.dart';
import '../services/app_session.dart';
import '../theme/app_theme.dart';
import '../utils/attachment_launcher.dart';
import '../utils/platform_file_io.dart' as platform_file;
import '../widgets/app_toast.dart';

class LampiranPreview extends StatelessWidget {
  const LampiranPreview({
    super.key,
    required this.lampiran,
    this.compact = false,
    this.allowPlayback = false,
    this.allowOpen = false,
    this.height,
    this.showShare = false,
    this.showDownload = false,
    this.shareText,
  });

  final LampiranPengumuman lampiran;
  final bool compact;
  final bool allowPlayback;
  final bool allowOpen;
  final double? height;
  final bool showShare;
  final bool showDownload;
  final String? shareText;

  static String namaAman(String nama) {
    final String aman = nama.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    return aman.isEmpty ? 'lampiran' : aman;
  }

  /// Mengambil konten file yang sebenarnya, bukan nama/path file.
  /// Memakai header Bearer yang sama dengan endpoint API lain dan bisa
  /// disuntik [client] untuk pengujian.
  static Future<Uint8List?> muatBytes(
    LampiranPengumuman lampiran, {
    http.Client? client,
  }) async {
    final Uint8List? decoded = lampiran.decodeBytes();
    if (decoded != null && decoded.isNotEmpty) return decoded;
    final List<String> candidates = <String>[
      (lampiran.previewUrl() ?? '').trim(),
      (lampiran.resolvedUrl() ?? '').trim(),
    ].where((String u) => u.isNotEmpty).toSet().toList();
    if (candidates.isEmpty) return null;
    final http.Client httpClient = client ?? http.Client();
    try {
      for (final String url in candidates) {
        try {
          final http.Response resp = await httpClient
              .get(
                Uri.parse(url),
                headers: ApiConfig.fileHeaders(AppSession.token),
              )
              .timeout(const Duration(seconds: 120));
          if (resp.statusCode >= 200 &&
              resp.statusCode < 300 &&
              resp.bodyBytes.isNotEmpty) {
            return resp.bodyBytes;
          }
        } catch (_) {}
      }
    } finally {
      if (client == null) httpClient.close();
    }
    return null;
  }

  static Future<Uint8List?> _bytesLampiran(
    LampiranPengumuman lampiran, {
    http.Client? client,
  }) =>
      muatBytes(lampiran, client: client);

  static Future<void> bagikan(
    LampiranPengumuman lampiran, {
    String? text,
  }) async {
    try {
      final Uint8List? bytes = await _bytesLampiran(lampiran);
      if (bytes == null) {
        AppToast.error(
          'Gagal mengunduh lampiran. Periksa koneksi lalu coba lagi.',
        );
        return;
      }
      final String name =
          'hris_${DateTime.now().microsecondsSinceEpoch}_${namaAman(lampiran.namaFile)}';
      await impl.shareLampiran(bytes, name, text: text, mime: lampiran.mime);
    } catch (_) {
      AppToast.error('Gagal membagikan lampiran. Coba lagi.');
    }
  }

  static Future<void> unduh(
    LampiranPengumuman lampiran, {
    BuildContext? context,
    http.Client? client,
  }) async {
    bool dialogDibuka = false;
    try {
      if (context?.mounted == true) {
        showDialog<void>(
          context: context!,
          barrierDismissible: false,
          builder: (_) => const AlertDialog(
            content: SizedBox(
              height: 74,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  CircularProgressIndicator(strokeWidth: 2),
                  SizedBox(height: 14),
                  Text('Mengunduh lampiran...'),
                ],
              ),
            ),
          ),
        );
        dialogDibuka = true;
      }
      final Uint8List? bytes = await _bytesLampiran(lampiran, client: client);
      if (bytes == null) {
        AppToast.error(
          'Gagal mengunduh lampiran. Periksa koneksi lalu coba lagi.',
        );
        return;
      }
      final String name = namaAman(lampiran.namaFile);
      final String? path = await impl.unduhLampiranBytes(
        bytes,
        name,
        mime: lampiran.mime,
      );
      if (path == null) {
        AppToast.error('Gagal menyimpan lampiran. Coba lagi.');
        return;
      }
      AppToast.success('Lampiran diunduh: $path');
    } catch (_) {
      AppToast.error('Gagal mengunduh lampiran. Coba lagi.');
    } finally {
      if (dialogDibuka && context?.mounted == true) {
        Navigator.of(context!, rootNavigator: true).pop();
      }
    }
  }

  Future<void> _bukaPenuh(BuildContext context) {
    // Semua lampiran server dibuka di browser/tab web baru agar jenis file
    // (foto, PDF, dokumen) tampil langsung sesuai dukungan browser.
    return bukaLampiran(context, lampiran: lampiran, shareText: shareText);
  }

  static Future<void> bukaLampiran(
    BuildContext? context, {
    required LampiranPengumuman lampiran,
    String? shareText,
    NavigatorState? navigator,
  }) async {
    final NavigatorState? nav =
        navigator ?? (context == null ? null : Navigator.of(context));
    // Coba buka di browser eksternal / tab baru terlebih dahulu.
    final String? urlBrowser = lampiran.previewUrl();
    if (urlBrowser != null && urlBrowser.isNotEmpty) {
      if (await bukaLampiranDiBrowser(urlBrowser)) return;
    }

    final String? resolvedUrl = lampiran.previewUrl();
    final Uint8List? decodedBytes = lampiran.decodeBytes();

    if (lampiran.isImage) {
      if (nav == null) return;
      if (decodedBytes == null &&
          (resolvedUrl == null || resolvedUrl.isEmpty)) {
        AppToast.warning('Pratinjau gambar tidak tersedia.');
        return;
      }
      await nav.push<void>(
        MaterialPageRoute<void>(
          builder: (_) => _LampiranImageViewer(
            lampiran: lampiran,
            bytes: decodedBytes,
            shareText: shareText,
          ),
        ),
      );
      return;
    }
    if (lampiran.isVideo) {
      if (nav == null) return;
      if ((resolvedUrl == null || resolvedUrl.isEmpty) &&
          (decodedBytes == null || decodedBytes.isEmpty)) {
        AppToast.warning('Pratinjau video tidak tersedia.');
        return;
      }
      await nav.push<void>(
        MaterialPageRoute<void>(
          builder: (_) => _LampiranVideoViewer(
            lampiran: lampiran,
            url: resolvedUrl,
            bytes: decodedBytes,
            shareText: shareText,
          ),
        ),
      );
      return;
    }

    if ((resolvedUrl == null || resolvedUrl.isEmpty) &&
        (decodedBytes == null || decodedBytes.isEmpty)) {
      AppToast.warning('Dokumen tidak tersedia.');
      return;
    }
    if (context != null && !context.mounted) return;
    await unduh(lampiran, context: context);
  }

  static Future<void> bukaFile(
    BuildContext context,
    PlatformFile file, {
    String? shareText,
  }) async {
    final NavigatorState nav = Navigator.of(context);
    final String nama = file.name;
    final String mime = LampiranPengumuman.mimeDariNama(nama);
    Uint8List? bytes = file.bytes;
    if (bytes == null && !kIsWeb && (file.path ?? '').isNotEmpty) {
      try {
        bytes = await platform_file.readFileBytes(file.path!);
      } catch (_) {}
    }
    if (bytes == null || bytes.isEmpty) {
      AppToast.warning('Pratinjau tidak tersedia. File mungkin terlalu besar.');
      return;
    }
    final LampiranPengumuman lampiran = LampiranPengumuman(
      dataUrl: 'data:$mime;base64,${base64Encode(bytes)}',
      namaFile: nama,
      mime: mime,
    );
    await bukaLampiran(
      null,
      lampiran: lampiran,
      shareText: shareText ?? nama,
      navigator: nav,
    );
  }

  @override
  Widget build(BuildContext context) {
    final double tinggi = height ?? (compact ? 90 : 160);
    final bool bisaDibuka = allowOpen;

    Widget preview;
    if (lampiran.isImage) {
      preview = _buildGambar(tinggi);
    } else if (lampiran.isVideo && allowPlayback) {
      preview = _VideoPreview(lampiran: lampiran, height: tinggi);
    } else {
      preview = _buildIkonVideoAtauFile();
    }
    if (bisaDibuka && !lampiran.isVideo) {
      preview = GestureDetector(
        onTap: () => _bukaPenuh(context),
        child: preview,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        preview,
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
            if (bisaDibuka && (!compact || lampiran.isVideo || (!lampiran.isImage && !lampiran.isVideo)))
              if (lampiran.isImage || lampiran.isVideo)
                IconButton(
                  onPressed: () => _bukaPenuh(context),
                  icon: const Icon(Icons.fullscreen_rounded, size: 18),
                  color: AppColors.primary,
                  tooltip: 'Lihat lebih besar',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 32,
                    minHeight: 32,
                  ),
                )
              else
                IconButton(
                  onPressed: () => unduh(lampiran, context: context),
                  icon: const Icon(Icons.download_rounded, size: 18),
                  color: AppColors.primary,
                  tooltip: 'Unduh lampiran',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 32,
                    minHeight: 32,
                  ),
                ),
            if (showDownload && (lampiran.isImage || lampiran.isVideo) && compact)
              IconButton(
                onPressed: () => unduh(lampiran, context: context),
                icon: const Icon(Icons.download_rounded, size: 18),
                color: AppColors.primary,
                tooltip: 'Unduh lampiran',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              ),
            if (showShare)
              IconButton(
                onPressed: () =>
                    LampiranPreview.bagikan(lampiran, text: shareText),
                icon: const Icon(Icons.share_outlined, size: 18),
                color: AppColors.primary,
                tooltip: 'Buka / Bagikan Lampiran',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildGambar(double tinggi) {
    return _LampiranBytesView(
      lampiran: lampiran,
      height: tinggi,
      builder: (Uint8List bytes) => ClipRRect(
        borderRadius: BorderRadius.circular(compact ? 10 : 12),
        child: Image.memory(
          bytes,
          height: tinggi,
          width: double.infinity,
          fit: compact ? BoxFit.cover : BoxFit.contain,
          errorBuilder: (_, _, _) => _gambarFallback(tinggi),
        ),
      ),
      errorBuilder: () => _gambarFallback(tinggi),
    );
  }

  Widget _gambarFallback(double tinggi) {
    return Container(
      height: tinggi,
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      color: Colors.grey.shade100,
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Icon(
            Icons.broken_image_outlined,
            color: AppColors.textSecondary,
          ),
          const SizedBox(height: 6),
          Text(
            lampiran.ekstensi.isEmpty
                ? 'Gambar tidak dapat ditampilkan'
                : 'Gambar tidak dapat ditampilkan (.${lampiran.ekstensi})',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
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
              lampiran.isVideo
                  ? 'Video: ${lampiran.namaFile}'
                  : lampiran.namaFile,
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

class _LampiranBytesView extends StatefulWidget {
  const _LampiranBytesView({
    required this.lampiran,
    required this.builder,
    this.bytes,
    this.errorBuilder,
    this.height,
  });

  final LampiranPengumuman lampiran;
  final Uint8List? bytes;
  final Widget Function(Uint8List bytes) builder;
  final Widget Function()? errorBuilder;
  final double? height;

  @override
  State<_LampiranBytesView> createState() => _LampiranBytesViewState();
}

class _LampiranBytesViewState extends State<_LampiranBytesView> {
  Uint8List? _bytes;
  bool _memuat = true;
  bool _gagal = false;

  @override
  void initState() {
    super.initState();
    _bytes = widget.bytes ?? widget.lampiran.decodeBytes();
    _memuat = _bytes == null || _bytes!.isEmpty;
    _gagal = false;
    if (_memuat) _muat();
  }

  Future<void> _muat() async {
    if (!mounted) return;
    setState(() {
      _memuat = true;
      _gagal = false;
    });
    final Uint8List? bytes = await LampiranPreview.muatBytes(widget.lampiran);
    if (!mounted) return;
    setState(() {
      _bytes = bytes;
      _memuat = false;
      _gagal = bytes == null || bytes.isEmpty;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_memuat) {
      return SizedBox(
        height: widget.height,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const CircularProgressIndicator(strokeWidth: 2),
              const SizedBox(height: 8),
              Text(
                'Lampiran sedang dimuat',
                style: TextStyle(
                  fontSize: 11,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (_gagal || _bytes == null || _bytes!.isEmpty) {
      final Widget? kustom = widget.errorBuilder?.call();
      if (kustom != null) return kustom;
      return Container(
        height: widget.height,
        width: double.infinity,
        color: Colors.grey.shade100,
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(Icons.broken_image_outlined,
                color: AppColors.textSecondary),
            const SizedBox(height: 6),
            const Text('Lampiran tidak dapat dimuat',
                style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
            TextButton.icon(
              onPressed: _muat,
              icon: const Icon(Icons.refresh, size: 16),
              label: const Text('Coba lagi'),
            ),
          ],
        ),
      );
    }
    return widget.builder(_bytes!);
  }
}

class _LampiranImageViewer extends StatelessWidget {
  const _LampiranImageViewer({
    required this.lampiran,
    this.bytes,
    this.shareText,
  });

  final LampiranPengumuman lampiran;
  final Uint8List? bytes;
  final String? shareText;

  @override
  Widget build(BuildContext context) {
    final Widget fallback = Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(
              Icons.broken_image_outlined,
              color: Colors.white70,
              size: 42,
            ),
            const SizedBox(height: 10),
            Text(
              lampiran.ekstensi.isEmpty
                  ? 'Gambar tidak dapat ditampilkan'
                  : 'Gambar tidak dapat ditampilkan (.${lampiran.ekstensi})',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white),
            ),
          ],
        ),
      ),
    );
    final Widget image = _LampiranBytesView(
      lampiran: lampiran,
      bytes: bytes,
      errorBuilder: () => fallback,
      builder: (Uint8List data) => Image.memory(
        data,
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) => fallback,
      ),
    );

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(
          lampiran.namaFile,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 14),
        ),
        actions: <Widget>[
          IconButton(
            onPressed: () => LampiranPreview.bagikan(lampiran, text: shareText),
            icon: const Icon(Icons.share_outlined),
            tooltip: 'Bagikan gambar',
          ),
        ],
      ),
      body: Center(
        child: InteractiveViewer(minScale: 0.5, maxScale: 6, child: image),
      ),
    );
  }
}

class _LampiranVideoViewer extends StatefulWidget {
  const _LampiranVideoViewer({
    required this.lampiran,
    this.url,
    this.bytes,
    this.shareText,
  });

  final LampiranPengumuman lampiran;
  final String? url;
  final Uint8List? bytes;
  final String? shareText;

  @override
  State<_LampiranVideoViewer> createState() => _LampiranVideoViewerState();
}

class _LampiranVideoViewerState extends State<_LampiranVideoViewer> {
  VideoPlayerController? _controller;
  bool _memuat = true;
  bool _gagal = false;

  @override
  void initState() {
    super.initState();
    _siapkan();
  }

  Future<void> _siapkan() async {
    setState(() {
      _memuat = true;
      _gagal = false;
    });
    VideoPlayerController? controller;
    try {
      final Uint8List? bytes = await LampiranPreview.muatBytes(widget.lampiran);
      if (bytes == null || bytes.isEmpty) {
        if (mounted) {
          setState(() {
            _controller = null;
            _memuat = false;
            _gagal = true;
          });
        }
        return;
      }
      controller = await impl.buatControllerVideo(
        bytes: bytes,
        namaFile: widget.lampiran.namaFile,
      );
      await controller.initialize().timeout(const Duration(seconds: 20));
      if (!mounted) {
        await controller.dispose();
        return;
      }
      controller.setLooping(true);
      setState(() {
        _controller = controller;
        _memuat = false;
      });
      await controller.play();
    } catch (_) {
      await controller?.dispose();
      if (mounted) {
        setState(() {
          _controller = null;
          _memuat = false;
          _gagal = true;
        });
      }
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  void _togglePlay() {
    final VideoPlayerController? controller = _controller;
    if (controller == null) return;
    if (controller.value.isPlaying) {
      controller.pause();
    } else {
      controller.play();
    }
  }

  String _formatDurasi(Duration durasi) {
    final int total = durasi.inSeconds;
    final String menit = (total ~/ 60).toString().padLeft(2, '0');
    final String detik = (total % 60).toString().padLeft(2, '0');
    return '$menit:$detik';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(
          widget.lampiran.namaFile,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 14),
        ),
        actions: <Widget>[
          IconButton(
            onPressed: () => LampiranPreview.bagikan(
              widget.lampiran,
              text: widget.shareText,
            ),
            icon: const Icon(Icons.share_outlined),
            tooltip: 'Bagikan video',
          ),
        ],
      ),
      body: _gagal
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    const Text(
                      'Video tidak dapat diputar. Periksa koneksi lalu coba lagi.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: _siapkan,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Coba lagi'),
                    ),
                  ],
                ),
              ),
            )
          : (_controller == null || _memuat)
          ? const Center(child: CircularProgressIndicator(color: Colors.white))
          : Center(
              child: AspectRatio(
                aspectRatio: _controller!.value.aspectRatio == 0
                    ? 16 / 9
                    : _controller!.value.aspectRatio,
                child: GestureDetector(
                  onTap: _togglePlay,
                  child: Stack(
                    alignment: Alignment.center,
                    children: <Widget>[
                      VideoPlayer(_controller!),
                      ValueListenableBuilder<VideoPlayerValue>(
                        valueListenable: _controller!,
                        builder: (_, VideoPlayerValue value, _) {
                          if (value.isPlaying) return const SizedBox.shrink();
                          return const Icon(
                            Icons.play_circle_fill,
                            size: 64,
                            color: Colors.white,
                          );
                        },
                      ),
                      Positioned(
                        left: 12,
                        right: 12,
                        bottom: 8,
                        child: ValueListenableBuilder<VideoPlayerValue>(
                          valueListenable: _controller!,
                          builder: (_, VideoPlayerValue value, _) {
                            final double maks =
                                value.duration.inMilliseconds > 0
                                    ? value.duration.inMilliseconds.toDouble()
                                    : 1;
                            final double posisi = value.position
                                .inMilliseconds
                                .clamp(0, maks.toInt())
                                .toDouble();
                            return Column(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Slider(
                                  value: posisi,
                                  max: maks,
                                  onChanged: (double v) => _controller!
                                      .seekTo(
                                        Duration(milliseconds: v.toInt()),
                                      ),
                                ),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: <Widget>[
                                    Text(
                                      _formatDurasi(value.position),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11,
                                      ),
                                    ),
                                    Text(
                                      _formatDurasi(value.duration),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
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
  bool _memuat = true;
  bool _gagal = false;

  @override
  void initState() {
    super.initState();
    _siapkan();
  }

  Future<void> _siapkan() async {
    setState(() {
      _memuat = true;
      _gagal = false;
    });
    VideoPlayerController? controller;
    try {
      final Uint8List? bytes = await LampiranPreview.muatBytes(widget.lampiran);
      if (bytes == null || bytes.isEmpty) {
        if (mounted) {
          setState(() {
            _memuat = false;
            _gagal = true;
          });
        }
        return;
      }
      controller = await impl.buatControllerVideo(
        bytes: bytes,
        namaFile: widget.lampiran.namaFile,
      );
      await controller.initialize().timeout(const Duration(seconds: 20));
      if (!mounted) {
        await controller.dispose();
        return;
      }
      controller.setLooping(true);
      controller.pause();
      setState(() {
        _controller = controller;
        _memuat = false;
      });
    } catch (_) {
      await controller?.dispose();
      if (mounted) {
        setState(() {
          _controller = null;
          _memuat = false;
          _gagal = true;
        });
      }
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_gagal) {
      return Container(
        height: widget.height,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.grey.shade200,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Text('Pratinjau video tidak tersedia'),
            TextButton.icon(
              onPressed: _siapkan,
              icon: const Icon(Icons.refresh, size: 16),
              label: const Text('Coba lagi'),
            ),
          ],
        ),
      );
    }
    if (_memuat || _controller == null) {
      return Container(
        height: widget.height,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.grey.shade100,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            CircularProgressIndicator(strokeWidth: 2),
            SizedBox(height: 6),
            Text(
              'Menyiapkan pratinjau videoâ€¦',
              style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
            ),
          ],
        ),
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

class LampiranViewer {
  const LampiranViewer._();

  static Future<String?> simpanBytes({
    required BuildContext context,
    required Uint8List bytes,
    required String fileName,
    String? mime,
  }) {
    return impl.simpanLampiranBytes(bytes, fileName, mime: mime);
  }

  static Future<String?> unduhBytes({
    required BuildContext context,
    required Uint8List bytes,
    required String fileName,
    String? mime,
  }) {
    return impl.unduhLampiranBytes(bytes, fileName, mime: mime);
  }

  static Future<void> buka(
    BuildContext context, {
    required String sumber,
    String? namaFile,
    String? mime,
  }) async {
    final String raw = sumber.trim();
    if (raw.isEmpty) {
      AppToast.warning('Lampiran tidak tersedia.');
      return;
    }
    final String namaDariUrl = raw.split('/').last.trim();
    final String nama = (namaFile ?? '').trim().isEmpty
        ? (namaDariUrl.isEmpty ? 'lampiran' : namaDariUrl)
        : namaFile!.trim();
    final bool jsonAtauData =
        raw.startsWith('{') || raw.startsWith('[') || raw.startsWith('data:');
    final LampiranPengumuman? parsed = jsonAtauData
        ? LampiranPengumuman.fromJsonValue(raw, namaFileFallback: nama)
        : null;
    String mimeDariData = '';
    if (raw.startsWith('data:')) {
      final int comma = raw.indexOf(',');
      if (comma > 5) mimeDariData = raw.substring(5, comma).split(';').first;
    }
    final String mimeDiberikan = (mime ?? '').trim();
    final String mimeFinal = mimeDariData.isNotEmpty
        ? mimeDariData
        : (parsed?.mime ??
            (mimeDiberikan.isNotEmpty &&
                    mimeDiberikan != 'application/octet-stream'
                ? mimeDiberikan
                : LampiranPengumuman.mimeDariNama(nama)));
    final LampiranPengumuman lampiran = LampiranPengumuman(
      dataUrl: parsed?.dataUrl ?? (raw.startsWith('data:') ? raw : ''),
      namaFile: parsed?.namaFile ?? nama,
      mime: mimeFinal,
      url: parsed?.url ?? (jsonAtauData ? null : raw),
      path: parsed?.path,
    );
    await LampiranPreview.bukaLampiran(
      context,
      lampiran: lampiran,
      shareText: namaFile,
    );
  }
}

class _LampiranPickerDraft {
  const _LampiranPickerDraft({required this.lampiran, required this.file});

  final LampiranPengumuman lampiran;
  final PlatformFile file;
}

class LampiranFileThumb extends StatelessWidget {
  const LampiranFileThumb({
    super.key,
    required this.file,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
  });

  final PlatformFile file;
  final double? width;
  final double? height;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final String mime = LampiranPengumuman.mimeDariNama(file.name);
    if (mime.startsWith('image/')) {
      final Uint8List? bytes = file.bytes;
      final Widget? fileImage = (!kIsWeb && (file.path ?? '').isNotEmpty)
          ? platform_file.fileImage(
              file.path!,
              width: width,
              height: height,
              fit: fit,
              errorBuilder: (_, _, _) => const Icon(Icons.image_outlined),
            )
          : null;
      if (bytes != null && bytes.isNotEmpty) {
        return Image.memory(
          bytes,
          width: width,
          height: height,
          fit: fit,
          errorBuilder: (_, _, _) => const Icon(Icons.image_outlined),
        );
      }
      return fileImage ?? const Icon(Icons.image_outlined);
    }
    if (mime.startsWith('video/')) {
      return _LampiranVideoThumb(
        file: file,
        width: width,
        height: height,
        fit: fit,
      );
    }
    return Icon(
      mime == 'application/pdf'
          ? Icons.picture_as_pdf_outlined
          : Icons.insert_drive_file_outlined,
      size: (width ?? 44) * 0.5,
      color: AppColors.primary,
    );
  }
}

class _LampiranVideoThumb extends StatefulWidget {
  const _LampiranVideoThumb({
    required this.file,
    this.width,
    this.height,
    required this.fit,
  });

  final PlatformFile file;
  final double? width;
  final double? height;
  final BoxFit fit;

  @override
  State<_LampiranVideoThumb> createState() => _LampiranVideoThumbState();
}

class _LampiranVideoThumbState extends State<_LampiranVideoThumb> {
  VideoPlayerController? _controller;
  bool _siap = false;

  @override
  void initState() {
    super.initState();
    _siapkan();
  }

  Future<void> _siapkan() async {
    VideoPlayerController? controller;
    try {
      Uint8List? bytes = widget.file.bytes;
      if (bytes == null && !kIsWeb && (widget.file.path ?? '').isNotEmpty) {
        bytes = await platform_file.readFileBytes(widget.file.path!);
      }
      if (bytes == null || bytes.isEmpty) return;
      controller = await impl.buatControllerVideo(
        url: null,
        bytes: bytes,
        namaFile: widget.file.name,
      );
      await controller.initialize().timeout(const Duration(seconds: 15));
      await controller.seekTo(const Duration(milliseconds: 120));
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _controller = controller;
        _siap = true;
      });
    } catch (_) {
      await controller?.dispose();
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_siap || _controller == null) {
      return SizedBox(
        width: widget.width,
        height: widget.height,
        child: const Icon(Icons.video_file_rounded, color: AppColors.primary),
      );
    }
    return Stack(
      alignment: Alignment.center,
      children: <Widget>[
        SizedBox(
          width: widget.width,
          height: widget.height,
          child: VideoPlayer(_controller!),
        ),
        const Icon(Icons.play_circle_fill, color: Colors.white, size: 30),
      ],
    );
  }
}

class LampiranPicker extends StatefulWidget {
  const LampiranPicker({
    super.key,
    required this.onChanged,
    this.initialFiles = const <PlatformFile>[],
    this.label = 'Lampiran (opsional)',
    this.hint = 'Bisa tambah lebih dari satu gambar, video, atau dokumen.',
    this.allowedExtensions,
    this.fileType = FileType.any,
    this.invalidMessage,
    this.canAddFile,
  });

  final void Function(List<PlatformFile> files) onChanged;
  final List<PlatformFile> initialFiles;
  final String label;
  final String hint;
  final List<String>? allowedExtensions;
  final FileType fileType;
  final String? invalidMessage;

  /// Validasi tambahan saat file dipilih. Return false untuk menolak file.
  final bool Function(PlatformFile file)? canAddFile;

  @override
  State<LampiranPicker> createState() => _LampiranPickerState();
}

class _LampiranPickerState extends State<LampiranPicker> {
  final List<_LampiranPickerDraft> _drafts = <_LampiranPickerDraft>[];
  bool _picking = false;

  @override
  void initState() {
    super.initState();
    for (final PlatformFile file in widget.initialFiles) {
      final _LampiranPickerDraft draft = _draftFromFile(file, null);
      _drafts.add(draft);
    }
  }

  _LampiranPickerDraft _draftFromFile(PlatformFile file, List<int>? bytes) {
    final List<int>? source = bytes ?? file.bytes;
    final String mime = LampiranPengumuman.mimeDariNama(file.name);
    return _LampiranPickerDraft(
      lampiran: LampiranPengumuman(
        dataUrl: source == null
            ? ''
            : 'data:$mime;base64,${base64Encode(source)}',
        namaFile: file.name,
        mime: mime,
      ),
      file: PlatformFile(
        name: file.name,
        size: source?.length ?? file.size,
        bytes: source == null ? null : Uint8List.fromList(source),
        path: file.path,
      ),
    );
  }

  Future<void> _pickFiles() async {
    if (_picking) return;
    setState(() => _picking = true);
    try {
      final FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: widget.allowedExtensions != null && widget.allowedExtensions!.isNotEmpty
            ? FileType.custom
            : widget.fileType,
        allowedExtensions: widget.allowedExtensions,
        allowMultiple: true,
        withData: kIsWeb,
      );
      if (!mounted || result == null || result.files.isEmpty) return;
      final Set<String>? allowed = widget.allowedExtensions
          ?.map((String e) => e.toLowerCase())
          .toSet();
      for (final PlatformFile file in result.files) {
        if (allowed != null) {
          final String ext = file.name.contains('.')
              ? file.name.split('.').last.toLowerCase()
              : '';
          if (!allowed.contains(ext)) {
            AppToast.error(widget.invalidMessage ?? 'Format file tidak didukung.');
            continue;
          }
        }
        if (widget.canAddFile != null && !widget.canAddFile!(file)) {
          AppToast.error(widget.invalidMessage ?? 'Format file tidak didukung.');
          continue;
        }
        final String? safePath = kIsWeb ? null : file.path;
        if (!kIsWeb && (safePath == null || safePath.isEmpty)) {
          AppToast.error('Gagal membaca file: ${file.name}');
          continue;
        }
        final bool perluPratinjau = kIsWeb || file.size <= 4 * 1024 * 1024;
        List<int>? bytes = perluPratinjau ? file.bytes : null;
        if (perluPratinjau && bytes == null && !kIsWeb && safePath != null) {
          bytes = await platform_file.readFileBytes(safePath);
        }
        _drafts.add(_draftFromFile(file, bytes));
      }
      setState(() {});
      _notify();
    } catch (e) {
      if (mounted) AppToast.error('Gagal membuka pemilih file: $e');
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  void _notify() {
    widget.onChanged(_drafts.map((_LampiranPickerDraft d) => d.file).toList());
  }

  void _removeAt(int index) {
    setState(() => _drafts.removeAt(index));
    _notify();
  }

  String _formatSize(int bytes) {
    if (bytes <= 0) return '';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  Widget _buildPickerPreview(_LampiranPickerDraft draft) {
    final LampiranPengumuman lampiran = draft.lampiran;
    final String size = _formatSize(draft.file.size);
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          InkWell(
            onTap: () => LampiranPreview.bukaFile(context, draft.file),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
              child: SizedBox(
                height: 120,
                width: double.infinity,
                child: LampiranFileThumb(
                  file: draft.file,
                  width: double.infinity,
                  height: 120,
                  fit: BoxFit.cover,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 4, 8),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        lampiran.namaFile,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                      ),
                      if (size.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(size, style: const TextStyle(fontSize: 10.5, color: AppColors.textSecondary)),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => LampiranPreview.bukaFile(context, draft.file),
                  icon: const Icon(Icons.visibility_outlined, size: 18),
                  color: AppColors.textSecondary,
                  tooltip: 'Lihat',
                  visualDensity: VisualDensity.compact,
                ),
                IconButton(
                  onPressed: () => _removeAt(_drafts.indexOf(draft)),
                  icon: const Icon(Icons.delete_outline_rounded, size: 18),
                  color: AppColors.danger,
                  tooltip: 'Hapus lampiran',
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool hasLabel = widget.label.trim().isNotEmpty;
    final bool hasHint = widget.hint.trim().isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (hasLabel) ...<Widget>[
          Text(widget.label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
        ],
        if (hasHint) ...<Widget>[
          Text(widget.hint, style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
          const SizedBox(height: 10),
        ],
        if (_drafts.isNotEmpty) ...<Widget>[
          for (int i = 0; i < _drafts.length; i++) ...<Widget>[
            _buildPickerPreview(_drafts[i]),
            const SizedBox(height: 10),
          ],
        ],
        InkWell(
          onTap: _picking ? null : _pickFiles,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border, style: BorderStyle.solid),
            ),
            child: Row(
              children: <Widget>[
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(color: const Color(0xFFF3F5F9), borderRadius: BorderRadius.circular(12)),
                  child: _picking
                      ? const Padding(padding: EdgeInsets.all(11), child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.cloud_upload_outlined, color: AppColors.textPrimary),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        _drafts.isEmpty ? 'Pilih File Lampiran' : 'Tambah Lampiran Lain',
                        style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        _drafts.isEmpty
                            ? 'Ketuk untuk memilih dokumen, gambar, atau file pendukung.'
                            : '${_drafts.length} file dipilih. Ketuk untuk menambah file lain.',
                        style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary, height: 1.4),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(Icons.add_circle_outline_rounded, color: AppColors.textSecondary),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class LampiranDaftar extends StatelessWidget {
  const LampiranDaftar({
    super.key,
    required this.value,
    this.title = 'LAMPIRAN',
    this.height = 110,
    this.showDownload = true,
    this.showShare = true,
    this.showTitle = true,
  });

  final dynamic value;
  final String title;
  final double height;
  final bool showDownload;
  final bool showShare;
  final bool showTitle;

  @override
  Widget build(BuildContext context) {
    final List<LampiranPengumuman> items = LampiranPengumuman.listFromJsonValue(
      value,
    );
    if (items.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (showTitle) ...<Widget>[
          Text(
            items.length > 1 ? '$title (${items.length})' : title,
            style: const TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.6,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
        ],
        for (final LampiranPengumuman item in items) ...<Widget>[
          LampiranPreview(
            lampiran: item,
            compact: true,
            height: height,
            allowPlayback: true,
            allowOpen: true,
            showDownload: showDownload,
            showShare: showShare,
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}
