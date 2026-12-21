import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../config/api_config.dart';
import 'app_session.dart';

class AvatarServiceException implements Exception {
  const AvatarServiceException(this.message);

  final String message;

  @override
  String toString() => message;
}

class AvatarService {
  const AvatarService._();

  /// Mengunggah foto profil untuk akun karyawan lewat `upload_avatar.php`.
  /// Server menyimpan foto pada `users.avatar` berdasarkan employee_id dan
  /// mengembalikan nilai avatar yang tersimpan.
  static Future<String> upload({
    int? employeeId,
    required String username,
    required List<int> bytes,
    String filename = 'avatar.jpg',
    String? mimeType,
    http.Client? client,
  }) async {
    if (bytes.isEmpty) {
      throw const AvatarServiceException('File foto profil kosong.');
    }

    final http.Client httpClient = client ?? http.Client();
    try {
      final String? token = await AppSession.resolveToken();
      final String namaFile = filename.trim().isEmpty ? 'avatar.jpg' : filename.trim();
      final http.MultipartRequest request = http.MultipartRequest(
        'POST',
        ApiConfig.uri('upload_avatar.php'),
      )
        ..headers.addAll(ApiConfig.authHeadersMultipart(token))
        ..fields['username'] = username.trim()
        ..files.add(
          http.MultipartFile.fromBytes(
            'avatar',
            bytes,
            filename: namaFile,
            contentType: MediaType.parse(mimeType ?? 'image/jpeg'),
          ),
        );
      if (employeeId != null && employeeId > 0) {
        request.fields['employee_id'] = employeeId.toString();
      }

      final http.StreamedResponse streamed =
          await httpClient.send(request).timeout(const Duration(seconds: 30));
      final http.Response response = await http.Response.fromStream(streamed);

      dynamic decoded;
      try {
        decoded = jsonDecode(response.body);
      } on FormatException {
        decoded = null;
      }
      final Map<String, dynamic>? envelope =
          decoded is Map<String, dynamic> ? decoded : null;
      final String? serverMessage = envelope?['message']?.toString().trim();
      final String status =
          (envelope?['status'] ?? '').toString().trim().toLowerCase();
      final bool sukses = response.statusCode >= 200 &&
          response.statusCode < 300 &&
          (status == 'success' || status == 'ok' || envelope?['success'] == true);
      if (!sukses) {
        throw AvatarServiceException(
          serverMessage != null && serverMessage.isNotEmpty
              ? serverMessage
              : 'Gagal mengunggah foto profil (HTTP ${response.statusCode}).',
        );
      }

      final String avatar = (envelope?['avatar'] ?? '').toString().trim();
      if (avatar.isEmpty) {
        throw const AvatarServiceException(
          'Server tidak mengembalikan nilai foto profil.',
        );
      }
      return avatar;
    } on AvatarServiceException {
      rethrow;
    } catch (_) {
      throw const AvatarServiceException('Gagal terhubung ke server.');
    } finally {
      if (client == null) httpClient.close();
    }
  }
}
