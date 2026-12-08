import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../config/api_config.dart';

class LampiranPengumuman {
  const LampiranPengumuman({
    this.dataUrl = '',
    required this.namaFile,
    required this.mime,
    this.url,
    this.path,
  });

  final String dataUrl;
  final String namaFile;
  final String mime;
  final String? url;
  final String? path;

  String get ekstensi {
    final String nama = namaFile.trim();
    final int titik = nama.lastIndexOf('.');
    return titik >= 0 && titik < nama.length - 1
        ? nama.substring(titik + 1).toLowerCase()
        : '';
  }

  bool get isImage => mime.startsWith('image/');
  bool get isVideo => mime.startsWith('video/');
  bool get isRemote => (url ?? '').isNotEmpty || (path ?? '').isNotEmpty;

  String? resolvedUrl() {
    final String raw = (url ?? '').isNotEmpty ? url!.trim() : (path ?? '').trim();
    if (raw.isEmpty) return null;
    final String resolved = ApiConfig.resolveFileUrl(raw);
    return resolved.isEmpty ? null : resolved;
  }

  String? previewUrl() {
    final String? resolved = resolvedUrl();
    if (resolved == null || resolved.isEmpty) return resolved;
    final Uri? uri = Uri.tryParse(resolved);
    if (uri == null) return resolved;
    final String? relative = ApiConfig.managedRelativePath(uri.path);
    if (relative != null) {
      return ApiConfig.lampiranProxyUrl(relative);
    }
    return resolved;
  }

  Uint8List? decodeBytes() {
    if (dataUrl.isEmpty) return null;
    try {
      final String raw = dataUrl.contains(',') ? dataUrl.split(',').last : dataUrl;
      return base64Decode(raw);
    } catch (_) {
      return null;
    }
  }

  Map<String, String> toJsonMap() => <String, String>{
        'dataUrl': dataUrl,
        'namaFile': namaFile,
        'mime': mime,
        if (url != null && url!.isNotEmpty) 'url': url!,
        if (path != null && path!.isNotEmpty) 'path': path!,
      };

  String toJsonValue() => jsonEncode(toJsonMap());

  static String _mimeDariDataUrl(String dataUrl) {
    if (!dataUrl.startsWith('data:') || !dataUrl.contains(';base64,')) {
      return 'application/octet-stream';
    }
    return dataUrl.substring(5, dataUrl.indexOf(';base64,'));
  }

  static String mimeDariNama(String nama) {
    final String ext = nama.toLowerCase().split('.').last;
    const Map<String, String> map = <String, String>{
      'pdf':'application/pdf','doc':'application/msword',
      'docx':'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
      'xls':'application/vnd.ms-excel',
      'xlsx':'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      'ppt':'application/vnd.ms-powerpoint',
      'pptx':'application/vnd.openxmlformats-officedocument.presentationml.presentation',
      'png':'image/png','jpg':'image/jpeg','jpeg':'image/jpeg',
      'webp':'image/webp','gif':'image/gif','bmp':'image/bmp','heic':'image/heic','svg':'image/svg+xml',
      'txt':'text/plain','csv':'text/csv','rtf':'application/rtf',
      'json':'application/json','xml':'application/xml',
      'mp4':'video/mp4','m4v':'video/x-m4v',
      'mov':'video/quicktime','webm':'video/webm','mkv':'video/x-matroska',
      'avi':'video/x-msvideo','3gp':'video/3gpp','mpg':'video/mpeg',
      'mpeg':'video/mpeg','ogg':'video/ogg',
      'zip':'application/zip','rar':'application/vnd.rar','7z':'application/x-7z-compressed',
    };
    return map[ext] ?? 'application/octet-stream';
  }

  static List<LampiranPengumuman> listFromJsonValue(
    dynamic value, {
    String? namaFileFallback,
  }) {
    if (value == null) return const <LampiranPengumuman>[];
    if (value is List) {
      return value
          .map((dynamic e) =>
              fromJsonValue(e, namaFileFallback: namaFileFallback))
          .whereType<LampiranPengumuman>()
          .toList();
    }
    if (value is String) {
      final String raw = value.trim();
      if (raw.isEmpty) return const <LampiranPengumuman>[];
      if (raw.startsWith('[')) {
        try {
          final dynamic decoded = jsonDecode(raw);
          if (decoded is List) {
            return listFromJsonValue(
              decoded,
              namaFileFallback: namaFileFallback,
            );
          }
        } catch (_) {}
      }
    }
    final LampiranPengumuman? satu =
        fromJsonValue(value, namaFileFallback: namaFileFallback);
    return satu == null
        ? const <LampiranPengumuman>[]
        : <LampiranPengumuman>[satu];
  }

  static LampiranPengumuman? fromJsonValue(
    dynamic value, {
    String? namaFileFallback,
  }) {
    if (value == null) return null;
    if (value is Map<String, dynamic>) {
      final String dataUrl = (value['dataUrl'] ?? value['data_url'] ?? '').toString();
      final String url =
          (value['url'] ?? value['file_url'] ?? value['file'] ?? '').toString();
      final String path = (value['path'] ?? '').toString();
      final bool hasAttachment = value['has_attachment'] == true;
      if (dataUrl.isEmpty && url.isEmpty && path.isEmpty && !hasAttachment) {
        return null;
      }
        final String nama = (value['namaFile'] ??
                value['name'] ??
                value['file_name'] ??
                value['original_name'] ??
                namaFileFallback ??
                'lampiran')
            .toString();
        final String namaFinal = nama.isEmpty ? 'lampiran' : nama;
        final String mimeMentah = (value['mime'] ??
                value['file_mime'] ??
                value['type'] ??
                value['mime_type'] ??
                (dataUrl.isNotEmpty
                    ? _mimeDariDataUrl(dataUrl)
                    : mimeDariNama(namaFinal)))
            .toString();
        final String mimeFinal =
            mimeMentah.isEmpty ||
                    !mimeMentah.contains('/') ||
                    mimeMentah == 'application/octet-stream'
                ? mimeDariNama(namaFinal)
                : mimeMentah;
        return LampiranPengumuman(
          dataUrl: dataUrl,
          namaFile: namaFinal,
          mime: mimeFinal,
          url: url.isEmpty ? null : url,
          path: path.isEmpty ? null : path,
        );
    }
    if (value is List) {
      final List<LampiranPengumuman> list =
          listFromJsonValue(value, namaFileFallback: namaFileFallback);
      return list.isEmpty ? null : list.first;
    }
    final String raw = value.toString().trim();
    if (raw.isEmpty) return null;
    try {
      final dynamic decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return fromJsonValue(decoded, namaFileFallback: namaFileFallback);
      }
      if (decoded is List) {
        final List<LampiranPengumuman> list =
            listFromJsonValue(decoded, namaFileFallback: namaFileFallback);
        return list.isEmpty ? null : list.first;
      }
    } catch (_) {}
    // Plain URL/path string
    if (raw.startsWith('http://') ||
        raw.startsWith('https://') ||
        raw.startsWith('uploads/') ||
        raw.contains('/uploads/') ||
        raw.startsWith('storage/') ||
        raw.contains('/storage/')) {
      final String nama = namaFileFallback ?? raw.split('/').last;
      return LampiranPengumuman(
        dataUrl: '',
        namaFile: nama,
        mime: mimeDariNama(nama),
        url: raw,
      );
    }
    return LampiranPengumuman(
      dataUrl: raw,
      namaFile: namaFileFallback ?? 'lampiran',
      mime: _mimeDariDataUrl(raw),
    );
  }
}
