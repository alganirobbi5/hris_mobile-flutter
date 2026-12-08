import 'package:flutter/foundation.dart';

class ApiConfig {
  const ApiConfig._();

  /// URL backend produksi VPS.
  /// Bisa di-override saat build/run dengan:
  /// flutter build apk --release --dart-define=API_BASE_URL=https://31.97.199.58/HRM/src/api
  static const String _defaultBaseUrl = 'http://31.97.199.58/HRM/src/api';
  static const String _envBaseUrl = String.fromEnvironment('API_BASE_URL');

  static String get baseUrl {
    final String configured = _envBaseUrl.trim().isNotEmpty
        ? _envBaseUrl.trim()
        : _defaultBaseUrl;
    if (!kIsWeb) return configured;

    final Uri? parsed = Uri.tryParse(configured);
    final String origin = Uri.base.origin;
    // Di web, pakai origin aktif (HTTPS) untuk menghindari mixed content.
    if (origin.isNotEmpty && !origin.startsWith('null')) {
      final String path = parsed?.path.isNotEmpty == true
          ? parsed!.path
          : '/HRM/src/api';
      return '$origin$path';
    }
    if (parsed != null && parsed.scheme == 'http') {
      return parsed.replace(scheme: 'https').toString();
    }
    return configured;
  }

  static const Duration requestTimeout = Duration(seconds: 15);

  /// Kunci token yang dipakai backend Bearer Auth yang baru.
  static const String authTokenPrefKey = 'auth_token';

  /// Kunci lama tetap dibaca/ditulis untuk kompatibilitas sesi existing.
  static const String tokenPrefKey = 'api_token';
  static const String employeeIdPrefKey = 'employee_id';

  /// Header standar untuk request JSON yang butuh autentikasi.
  static Map<String, String> authHeaders(String? token) {
    final Map<String, String> headers = <String, String>{
      'Content-Type': 'application/json',
    };
    if (token != null && token.trim().isNotEmpty) {
      final String bearer = 'Bearer ${token.trim()}';
      headers['Authorization'] = bearer;
      headers['X-Authorization'] = bearer;
    }
    return headers;
  }

  /// Header untuk mengambil file lampiran (gambar/video/dokumen).
  /// Endpoint file menerima Bearer yang sama seperti endpoint JSON lain.
  static Map<String, String> fileHeaders(String? token) {
    final Map<String, String> headers = <String, String>{
      'Accept': 'image/*,video/*,application/octet-stream,*/*',
    };
    if (token != null && token.trim().isNotEmpty) {
      final String bearer = 'Bearer ${token.trim()}';
      headers['Authorization'] = bearer;
      headers['X-Authorization'] = bearer;
    }
    return headers;
  }

  /// Header untuk MultipartRequest: jangan set Content-Type manual.
  static Map<String, String> authHeadersMultipart(String? token) {
    final Map<String, String> headers = <String, String>{
      'Accept': 'application/json',
    };
    if (token != null && token.trim().isNotEmpty) {
      final String bearer = 'Bearer ${token.trim()}';
      headers['Authorization'] = bearer;
      headers['X-Authorization'] = bearer;
    }
    return headers;
  }

  static Uri uri(String path) {
    final String normalizedBase = baseUrl.endsWith('/')
        ? baseUrl.substring(0, baseUrl.length - 1)
        : baseUrl;
    final String normalizedPath = path.startsWith('/')
        ? path.substring(1)
        : path;
    return Uri.parse('$normalizedBase/$normalizedPath');
  }

  static String get storageBaseUrl {
    final Uri? parsed = Uri.tryParse(baseUrl);
    if (parsed != null && parsed.hasScheme && parsed.host.isNotEmpty) {
      final String path = parsed.path.replaceAll('\\', '/');
      final int apiIdx = path.indexOf('/src/api');
      final String root = apiIdx >= 0 ? path.substring(0, apiIdx) : '';
      final String basePath = root.isEmpty ? '/HRM' : root;
      return Uri(
        scheme: parsed.scheme,
        host: parsed.host,
        port: parsed.hasPort ? parsed.port : null,
      ).replace(path: basePath).toString();
    }
    return 'https://hris.deswaintegragroup.id/HRM';
  }

  static String lampiranProxyUrl(String relativePath) {
    final String base = baseUrl.endsWith('/') ? baseUrl : '$baseUrl/';
    final String clean = relativePath.replaceAll('\\', '/').replaceFirst(RegExp(r'^/+'), '');
    return '${base}lampiran_file.php?path=${Uri.encodeComponent(clean)}';
  }

  /// Bagian path mulai dari folder lampiran terkelola (`uploads/` lama atau
  /// `storage/` baru), atau null bila path bukan lampiran.
  static String? managedRelativePath(String path) {
    final String normalized = path.replaceAll('\\', '/');
    int? best;
    for (final String root in const <String>['uploads/', 'storage/']) {
      int pos = normalized.indexOf(root);
      while (pos > 0 && normalized[pos - 1] != '/') {
        pos = normalized.indexOf(root, pos + 1);
      }
      if (pos >= 0 && (best == null || pos < best)) best = pos;
    }
    return best == null ? null : normalized.substring(best);
  }

  static String resolveFileUrl(String? rawValue) {
    final String raw = (rawValue ?? '').trim();
    if (raw.isEmpty) return '';
    if (raw.startsWith('data:') || raw.startsWith('blob:')) return raw;
    if (raw.startsWith('http://') || raw.startsWith('https://')) {
      final Uri? uri = Uri.tryParse(raw);
      if (uri != null) {
        final String? rel = managedRelativePath(uri.path);
        if (rel != null) return lampiranProxyUrl(rel);
      }
      return secureWebUrl(raw);
    }
    String clean = raw.replaceAll('\\', '/');
    while (clean.startsWith('../')) {
      clean = clean.substring(3);
    }
    if (clean.startsWith('/')) clean = clean.substring(1);
    if (clean.startsWith('HRM/')) clean = clean.substring(4);
    if (clean.startsWith('src/api/')) clean = clean.substring('src/api/'.length);
    final String? managed = managedRelativePath(clean);
    if (managed != null) {
      return lampiranProxyUrl(managed);
    }
    return '$storageBaseUrl/$clean';
  }

  static String secureWebUrl(String? url) {
    final String raw = (url ?? '').trim();
    if (raw.isEmpty) return '';
    final Uri? parsed = Uri.tryParse(raw);
    if (parsed == null) return resolveFileUrl(raw);
    if (parsed.scheme != 'http' && parsed.scheme != 'https') {
      return resolveFileUrl(raw);
    }
    if (!kIsWeb) {
      if (parsed.scheme == 'http') {
        final String host = parsed.host.toLowerCase();
        if (host == 'hris.deswaintegragroup.id' ||
            host == '31.97.199.58' ||
            host == 'www.hris.deswaintegragroup.id') {
          return parsed
              .replace(scheme: 'https', host: 'hris.deswaintegragroup.id')
              .toString();
        }
      }
      return raw;
    }
    if (parsed.scheme == 'http') {
      final String host = parsed.host.toLowerCase();
      if (host == 'hris.deswaintegragroup.id' ||
          host == '31.97.199.58' ||
          host == 'www.hris.deswaintegragroup.id') {
        return parsed
            .replace(scheme: 'https', host: 'hris.deswaintegragroup.id')
            .toString();
      }
      return parsed.replace(scheme: 'https').toString();
    }
    return raw;
  }
}
