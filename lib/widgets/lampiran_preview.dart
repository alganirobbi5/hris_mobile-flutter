import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'lampiran_preview_io.dart'
    if (dart.library.html) 'lampiran_preview_web.dart'
    as impl;

import '../config/api_config.dart';
import '../models/lampiran_pengumuman.dart';
import '../theme/app_theme.dart';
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
    this.shareText,
  });

  final LampiranPengumuman lampiran;
  final bool compact;
  final bool allowPlayback;
  final bool allowOpen;
  final double? height;
  final bool showShare;
  final String? shareText;

  static String namaAman(String nama) {
    final String aman = nama.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    return aman.isEmpty ? 'lampiran' : aman;
  }

  static Future<Uint8List?> _bytesLampiran(LampiranPengumuman lampiran) async {
    final Uint8List? bytes = lampiran.decodeBytes();
    if (bytes != null) return bytes;
    final String? url = lampiran.resolvedUrl();
    if (url == null) return null;
    final String resolved = ApiConfig.resolveFileUrl(url);
    if (resolved.isEmpty) return null;
    try {
      final http.Response resp = await http
          .get(Uri.parse(resolved))
          .timeout(const Duration(seconds: 120));
      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        return resp.bodyBytes;
      }
    } catch (_) {}
    return null;
  }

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

  Future<void> _bukaPenuh(BuildContext context) =>
      bukaLampiran(context, lampiran: lampiran, shareText: shareText);

  static Future<void> bukaLampiran(
    BuildContext? context, {
    required LampiranPengumuman lampiran,
    String? shareText,
    NavigatorState? navigator,
  }) async {
    final NavigatorState nav = navigator ?? Navigator.of(context!);
    final String? resolvedUrl = lampiran.resolvedUrl() == null
        ? null
        : ApiConfig.resolveFileUrl(lampiran.resolvedUrl());
    final Uint8List? decodedBytes = lampiran.decodeBytes();

    if (lampiran.isImage) {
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
            url: resolvedUrl,
            shareText: shareText,
          ),
        ),
      );
      return;
    }
    if (lampiran.isVideo) {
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
    if (resolvedUrl != null && resolvedUrl.isNotEmpty) {
      await _bukaDokumenEksternal(resolvedUrl);
      return;
    }
    await nav.push<void>(
      MaterialPageRoute<void>(
        builder: (_) => _LampiranDokumenViewer(
          lampiran: lampiran,
          bytes: decodedBytes,
          shareText: shareText,
        ),
      ),
    );
  }

  static Future<void> _bukaDokumenEksternal(String url) async {
    final Uri? uri = Uri.tryParse(url);
    if (uri == null) {
      AppToast.error('URL lampiran tidak valid.');
      return;
    }
    final bool dibuka = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
      webOnlyWindowName: '_blank',
    );
    if (!dibuka) {
      AppToast.error('Gagal membuka lampiran.');
    }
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
            if (bisaDibuka && (!compact || lampiran.isVideo))
              IconButton(
                onPressed: () => _bukaPenuh(context),
                icon: const Icon(Icons.fullscreen_rounded, size: 18),
                color: AppColors.primary,
                tooltip: 'Lihat lebih besar',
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
    final Uint8List? bytes = lampiran.decodeBytes();
    final String? resolvedUrl = lampiran.resolvedUrl() == null
        ? null
        : ApiConfig.resolveFileUrl(lampiran.resolvedUrl());
    final Widget fallback = _gambarFallback(tinggi, resolvedUrl);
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
          : (resolvedUrl != null && resolvedUrl.isNotEmpty
                ? Image.network(
                    resolvedUrl,
                    height: tinggi,
                    width: double.infinity,
                    fit: compact ? BoxFit.cover : BoxFit.contain,
                    cacheWidth: 900,
                    loadingBuilder:
                        (
                          BuildContext context,
                          Widget child,
                          ImageChunkEvent? loadingProgress,
                        ) {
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

  Widget _gambarFallback(double tinggi, String? resolvedUrl) {
    return Container(
      height: tinggi,
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      color: Colors.grey.shade100,
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            lampiran.isImage
                ? Icons.broken_image_outlined
                : Icons.insert_drive_file_outlined,
            color: AppColors.textSecondary,
          ),
          const SizedBox(height: 6),
          Text(
            lampiran.namaFile,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.textSecondary,
            ),
          ),
          if (resolvedUrl != null && resolvedUrl.isNotEmpty) ...<Widget>[
            const SizedBox(height: 6),
            TextButton(
              onPressed: () =>
                  LampiranPreview._bukaDokumenEksternal(resolvedUrl),
              child: const Text('Buka / Unduh File'),
            ),
          ],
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

class _LampiranImageViewer extends StatelessWidget {
  const _LampiranImageViewer({
    required this.lampiran,
    this.bytes,
    this.url,
    this.shareText,
  });

  final LampiranPengumuman lampiran;
  final Uint8List? bytes;
  final String? url;
  final String? shareText;

  @override
  Widget build(BuildContext context) {
    final String resolved = (url ?? '').trim().isNotEmpty
        ? ApiConfig.resolveFileUrl(url!)
        : '';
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
              lampiran.namaFile,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white),
            ),
            if (resolved.isNotEmpty) ...<Widget>[
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () =>
                    LampiranPreview._bukaDokumenEksternal(resolved),
                icon: const Icon(Icons.open_in_new),
                label: const Text('Buka / Unduh File'),
              ),
            ],
          ],
        ),
      ),
    );
    final Widget image = bytes != null
        ? Image.memory(
            bytes!,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => fallback,
          )
        : resolved.isNotEmpty
        ? Image.network(
            resolved,
            fit: BoxFit.contain,
            loadingBuilder:
                (
                  BuildContext context,
                  Widget child,
                  ImageChunkEvent? progress,
                ) {
                  if (progress == null) return child;
                  return const Center(
                    child: CircularProgressIndicator(color: Colors.white),
                  );
                },
            errorBuilder: (_, _, _) => fallback,
          )
        : fallback;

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
          if (resolved.isNotEmpty)
            IconButton(
              onPressed: () => LampiranPreview._bukaDokumenEksternal(resolved),
              icon: const Icon(Icons.open_in_browser),
              tooltip: 'Buka di Browser',
            ),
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
      final String url = ApiConfig.resolveFileUrl(widget.url);
      controller = await impl.buatControllerVideo(
        url: url.isEmpty ? null : url,
        bytes: widget.bytes,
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
          if ((widget.url ?? '').trim().isNotEmpty)
            IconButton(
              onPressed: () =>
                  LampiranPreview._bukaDokumenEksternal(widget.url!.trim()),
              icon: const Icon(Icons.open_in_new),
              tooltip: 'Buka di aplikasi lain',
            ),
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
      final String url = ApiConfig.resolveFileUrl(
        widget.lampiran.resolvedUrl(),
      );
      final Uint8List? bytes = url.isEmpty
          ? widget.lampiran.decodeBytes()
          : null;
      if (url.isEmpty && (bytes == null || bytes.isEmpty)) {
        if (mounted) {
          setState(() {
            _memuat = false;
            _gagal = true;
          });
        }
        return;
      }
      controller = await impl.buatControllerVideo(
        url: url.isEmpty ? null : url,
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
              'Menyiapkan pratinjau video…',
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

class _LampiranDokumenViewer extends StatefulWidget {
  const _LampiranDokumenViewer({
    required this.lampiran,
    this.bytes,
    this.shareText,
  });

  final LampiranPengumuman lampiran;
  final Uint8List? bytes;
  final String? shareText;

  @override
  State<_LampiranDokumenViewer> createState() => _LampiranDokumenViewerState();
}

class _LampiranDokumenViewerState extends State<_LampiranDokumenViewer> {
  WebViewController? _controller;
  String? _sumber;
  bool _memuat = true;
  bool _gagal = false;

  static const Set<String> _ekstensiOffice = <String>{
    'doc',
    'docx',
    'xls',
    'xlsx',
    'ppt',
    'pptx',
  };

  @override
  void initState() {
    super.initState();
    _siapkan();
  }

  Future<void> _siapkan() async {
    try {
      String sumber = ApiConfig.resolveFileUrl(widget.lampiran.resolvedUrl());
      if (sumber.isEmpty) {
        final Uint8List? bytes = widget.bytes;
        if (bytes == null || bytes.isEmpty) {
          if (mounted) setState(() => _gagal = true);
          return;
        }
        final String nama =
            'hris_dok_${DateTime.now().microsecondsSinceEpoch}_${LampiranPreview.namaAman(widget.lampiran.namaFile)}';
        sumber = await impl.uriSementara(
          bytes,
          nama,
          mime: widget.lampiran.mime,
        );
      }
      final String ext = sumber
          .split('?')
          .first
          .split('.')
          .last
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z0-9]'), '');
      final bool perluDocsViewer = !kIsWeb && _ekstensiOffice.contains(ext);
      final String target = perluDocsViewer
          ? 'https://docs.google.com/gview?embedded=true&url=${Uri.encodeComponent(sumber)}'
          : sumber;
      final WebViewController controller = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setNavigationDelegate(
          NavigationDelegate(
            onPageFinished: (_) {
              if (mounted) {
                setState(() => _memuat = false);
              }
            },
            onWebResourceError: (_) {
              if (mounted) {
                setState(() {
                  _memuat = false;
                  _gagal = true;
                });
              }
            },
          ),
        )
        ..loadRequest(Uri.parse(target));
      if (!mounted) return;
      setState(() {
        _controller = controller;
        _sumber = sumber;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _memuat = false;
          _gagal = true;
        });
      }
    }
  }

  Future<void> _bukaDiAplikasiLain() async {
    final Uri? uri = Uri.tryParse(_sumber ?? '');
    if (uri == null) {
      AppToast.warning('Tautan dokumen tidak tersedia.');
      return;
    }
    final bool dibuka = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );
    if (!dibuka && mounted) {
      AppToast.error('Tidak ada aplikasi yang dapat membuka dokumen ini.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.lampiran.namaFile,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: <Widget>[
          IconButton(
            onPressed: _bukaDiAplikasiLain,
            icon: const Icon(Icons.open_in_new),
            tooltip: 'Buka dengan aplikasi lain',
          ),
          IconButton(
            onPressed: () => LampiranPreview.bagikan(
              widget.lampiran,
              text: widget.shareText,
            ),
            icon: const Icon(Icons.share_outlined),
            tooltip: 'Bagikan / Simpan dokumen',
          ),
        ],
      ),
      body: Stack(
        children: <Widget>[
          if (_controller != null && !_gagal)
            WebViewWidget(controller: _controller!),
          if (_memuat && !_gagal)
            const Center(child: CircularProgressIndicator()),
          if (_gagal)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      Icons.insert_drive_file_rounded,
                      size: 56,
                      color: AppColors.primary,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Pratinjau tidak dapat ditampilkan',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      widget.lampiran.namaFile,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 18),
                    FilledButton.icon(
                      onPressed: _bukaDiAplikasiLain,
                      icon: const Icon(Icons.open_in_new),
                      label: const Text('Buka dengan aplikasi lain'),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: () => LampiranPreview.bagikan(
                        widget.lampiran,
                        text: widget.shareText,
                      ),
                      icon: const Icon(Icons.share_outlined),
                      label: const Text('Bagikan / Simpan'),
                    ),
                  ],
                ),
              ),
            ),
        ],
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
  });

  final void Function(List<PlatformFile> files) onChanged;
  final List<PlatformFile> initialFiles;
  final String label;
  final String hint;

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
        type: FileType.any,
        allowMultiple: true,
        withData: kIsWeb,
      );
      if (!mounted || result == null || result.files.isEmpty) return;
      for (final PlatformFile file in result.files) {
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

  Widget _buildPickerPreview(_LampiranPickerDraft draft) {
    final LampiranPengumuman lampiran = draft.lampiran;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        InkWell(
          onTap: () => LampiranPreview.bukaFile(context, draft.file),
          borderRadius: BorderRadius.circular(10),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              height: 110,
              width: double.infinity,
              child: LampiranFileThumb(
                file: draft.file,
                width: double.infinity,
                height: 110,
                fit: BoxFit.cover,
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                lampiran.namaFile,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            const Icon(
              Icons.fullscreen_rounded,
              size: 14,
              color: AppColors.primary,
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          widget.label,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        Text(
          widget.hint,
          style: const TextStyle(
            fontSize: 11.5,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 8),
        for (int i = 0; i < _drafts.length; i++) ...<Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(child: _buildPickerPreview(_drafts[i])),
              IconButton(
                onPressed: () => _removeAt(i),
                icon: const Icon(Icons.delete_outline, color: AppColors.danger),
                tooltip: 'Hapus lampiran',
              ),
            ],
          ),
          const SizedBox(height: 8),
        ],
        OutlinedButton.icon(
          onPressed: _picking ? null : _pickFiles,
          icon: const Icon(Icons.attach_file_rounded),
          label: Text(
            _drafts.isEmpty
                ? 'Pilih File'
                : 'Tambah Lampiran (${_drafts.length})',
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
  });

  final dynamic value;
  final String title;
  final double height;

  @override
  Widget build(BuildContext context) {
    final List<LampiranPengumuman> items = LampiranPengumuman.listFromJsonValue(
      value,
    );
    if (items.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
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
        for (final LampiranPengumuman item in items) ...<Widget>[
          LampiranPreview(
            lampiran: item,
            compact: true,
            height: height,
            allowPlayback: true,
            allowOpen: true,
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}
