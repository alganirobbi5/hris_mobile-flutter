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

  static String secureWebUrl(String? url) {
    final String raw = (url ?? '').trim();
    if (raw.isEmpty) return '';
    if (!kIsWeb) return raw;
    final Uri? parsed = Uri.tryParse(raw);
    if (parsed == null) return raw;
    if (parsed.scheme != 'http') return raw;
    final String host = parsed.host.toLowerCase();
    if (host == 'hris.deswaintegragroup.id' ||
        host == '31.97.199.58' ||
        host == 'www.hris.deswaintegragroup.id') {
      final Uri secure = parsed.replace(
        scheme: 'https',
        host: 'hris.deswaintegragroup.id',
      );
      return secure.toString();
    }
    return parsed.replace(scheme: 'https').toString();
  }
}
