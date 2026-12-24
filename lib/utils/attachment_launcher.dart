import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import '../config/api_config.dart';
import '../services/app_session.dart';

/// Mengubah alamat lampiran server menjadi tautan sementara, karena browser
/// luar tidak membawa token login. Mengembalikan null bila akses ditolak.
Future<String?> tautanLampiranSementara(
  String url, {
  http.Client? client,
}) async {
  final Uri? asal = Uri.tryParse(url);
  final String? path = asal?.queryParameters['path'];
  if (asal == null ||
      path == null ||
      !asal.path.endsWith('/lampiran_file.php')) {
    return url;
  }
  final http.Client httpClient = client ?? http.Client();
  try {
    final http.Response response = await httpClient
        .post(
          ApiConfig.uri('lampiran_tautan.php'),
          headers: ApiConfig.authHeaders(await AppSession.resolveToken()),
          body: jsonEncode(<String, dynamic>{'path': path}),
        )
        .timeout(const Duration(seconds: 15));
    dynamic decoded;
    try {
      decoded = jsonDecode(response.body);
    } on FormatException {
      decoded = null;
    }
    // Server lama belum punya endpoint ini; lampirannya masih bisa dibuka
    // langsung.
    if (response.statusCode == 404 && decoded is! Map) return url;
    final dynamic data = decoded is Map ? decoded['data'] : null;
    if (response.statusCode != 200 || data is! Map) return null;
    return asal
        .replace(
          queryParameters: <String, String>{
            'path': (data['path'] ?? path).toString(),
            'exp': data['exp'].toString(),
            'sig': data['sig'].toString(),
          },
        )
        .toString();
  } catch (_) {
    return null;
  } finally {
    if (client == null) httpClient.close();
  }
}

/// Membuka lampiran server di browser eksternal (Chrome di Android) atau tab
/// web baru. Mengembalikan false bila sumber bukan URL yang bisa dibuka
/// browser, misalnya data URL dari file lokal yang belum diunggah.
Future<bool> bukaLampiranDiBrowser(String sumber) async {
  final String raw = sumber.trim();
  if (raw.isEmpty || raw.startsWith('data:') || raw.startsWith('blob:')) {
    return false;
  }
  final String? resolved = await tautanLampiranSementara(
    ApiConfig.resolveFileUrl(raw),
  );
  if (resolved == null) return false;
  final Uri? uri = Uri.tryParse(resolved);
  if (uri == null ||
      !uri.hasScheme ||
      (uri.scheme != 'http' && uri.scheme != 'https')) {
    return false;
  }
  try {
    return await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
      webOnlyWindowName: '_blank',
    );
  } catch (_) {
    return false;
  }
}
