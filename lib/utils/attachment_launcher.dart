import 'package:url_launcher/url_launcher.dart';

import '../config/api_config.dart';

/// Membuka lampiran server di browser eksternal (Chrome di Android) atau tab
/// web baru. Mengembalikan false bila sumber bukan URL yang bisa dibuka
/// browser, misalnya data URL dari file lokal yang belum diunggah.
Future<bool> bukaLampiranDiBrowser(String sumber) async {
  final String raw = sumber.trim();
  if (raw.isEmpty || raw.startsWith('data:') || raw.startsWith('blob:')) {
    return false;
  }
  final String resolved = ApiConfig.resolveFileUrl(raw);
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
