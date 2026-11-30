import 'dart:convert';
import 'dart:typed_data';

class LampiranPengumuman {
  const LampiranPengumuman({
    required this.dataUrl,
    required this.namaFile,
    required this.mime,
  });

  final String dataUrl;
  final String namaFile;
  final String mime;

  bool get isImage => mime.startsWith('image/');

  bool get isVideo => mime.startsWith('video/');

  Uint8List? decodeBytes() {
    try {
      final String raw = dataUrl.contains(',')
          ? dataUrl.split(',').last
          : dataUrl;
      return base64Decode(raw);
    } catch (_) {
      return null;
    }
  }

  String toJsonValue() => jsonEncode(<String, String>{
    'dataUrl': dataUrl,
    'namaFile': namaFile,
    'mime': mime,
  });

  static String _mimeDariDataUrl(String dataUrl) {
    if (!dataUrl.startsWith('data:') || !dataUrl.contains(';base64,')) {
      return 'application/octet-stream';
    }
    return dataUrl.substring(5, dataUrl.indexOf(';base64,'));
  }

  static LampiranPengumuman? fromJsonValue(
    dynamic value, {
    String? namaFileFallback,
  }) {
    if (value == null) return null;
    if (value is Map<String, dynamic>) {
      final String dataUrl = (value['dataUrl'] ?? '').toString();
      if (dataUrl.isEmpty) return null;
      final String nama = (value['namaFile'] ?? namaFileFallback ?? 'lampiran')
          .toString();
      return LampiranPengumuman(
        dataUrl: dataUrl,
        namaFile: nama.isEmpty ? 'lampiran' : nama,
        mime: (value['mime'] ?? _mimeDariDataUrl(dataUrl)).toString(),
      );
    }
    final String raw = value.toString().trim();
    if (raw.isEmpty) return null;

    try {
      final dynamic decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return fromJsonValue(decoded, namaFileFallback: namaFileFallback);
      }
    } catch (_) {}

    return LampiranPengumuman(
      dataUrl: raw,
      namaFile: namaFileFallback ?? 'lampiran',
      mime: _mimeDariDataUrl(raw),
    );
  }
}
