import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../config/api_config.dart';
import '../utils/platform_file_io.dart' as platform_file;
import 'app_session.dart';

class EmployeeDocument {
  const EmployeeDocument({
    required this.id,
    required this.employeeId,
    required this.judul,
    required this.kategori,
    required this.fileName,
    required this.filePath,
    required this.mime,
    required this.size,
    required this.createdAt,
    this.employeeName = '',
    this.employeeUsername = '',
    this.employeeNik = '',
  });

  final int id;
  final int employeeId;
  final String judul;
  final String kategori;
  final String fileName;
  final String filePath;
  final String mime;
  final int size;
  final String createdAt;
  final String employeeName;
  final String employeeUsername;
  final String employeeNik;

  String get namaKaryawan {
    if (employeeName.trim().isNotEmpty) return employeeName.trim();
    if (employeeUsername.trim().isNotEmpty) return employeeUsername.trim();
    if (employeeNik.trim().isNotEmpty) return employeeNik.trim();
    return employeeId > 0 ? 'Karyawan #$employeeId' : 'Karyawan';
  }

  String get url => filePath.isEmpty ? '' : ApiConfig.resolveFileUrl(filePath);
  String get namaTampil => fileName.isNotEmpty ? fileName : judul;
  String get ekstensi {
    final String nama = namaTampil;
    return nama.contains('.') ? nama.split('.').last.toLowerCase() : '';
  }

  factory EmployeeDocument.fromJson(Map<String, dynamic> json) {
    return EmployeeDocument(
      id: _int(json['id']),
      employeeId: _int(json['employee_id']),
      judul: _text(json['judul'] ?? json['title']),
      kategori: _text(json['kategori'] ?? json['category']),
      fileName: _text(json['file_name'] ?? json['nama_file']),
      filePath: _text(json['file_path'] ?? json['path'] ?? json['url']),
      mime: _text(json['mime'] ?? json['file_mime']),
      size: _int(json['size']),
      createdAt: _text(json['created_at'] ?? json['tanggal']),
      employeeName: _text(json['employee_name']),
      employeeUsername: _text(json['employee_username']),
      employeeNik: _text(json['employee_nik']),
    );
  }

  static int _int(dynamic value) {
    if (value is int) return value;
    return int.tryParse(value?.toString().trim() ?? '') ?? 0;
  }

  static String _text(dynamic value) {
    final String text = (value ?? '').toString().trim();
    return text.toLowerCase() == 'null' ? '' : text;
  }
}

class EmployeeDocumentException implements Exception {
  const EmployeeDocumentException(this.message);

  final String message;

  @override
  String toString() => message;
}

class EmployeeDocumentService {
  const EmployeeDocumentService._();

  static const String endpoint = 'employee_documents.php';

  static Future<List<EmployeeDocument>> fetch({
    int? employeeId,
    bool semua = false,
    http.Client? client,
  }) async {
    final bool ownsClient = client == null;
    final http.Client httpClient = client ?? http.Client();
    try {
      final String? token = await AppSession.resolveToken();
      Uri uri = ApiConfig.uri(endpoint);
      if (semua) {
        uri = uri.replace(
          queryParameters: <String, String>{'semua': '1'},
        );
      } else if (employeeId != null && employeeId > 0) {
        uri = uri.replace(
          queryParameters: <String, String>{'employee_id': '$employeeId'},
        );
      }
      final http.Response response = await httpClient
          .get(uri, headers: ApiConfig.authHeaders(token))
          .timeout(ApiConfig.requestTimeout);
      final Map<String, dynamic> envelope = _decode(response.body);
      if (response.statusCode != 200 || envelope['success'] == false) {
        throw EmployeeDocumentException(
          _message(envelope, 'Gagal memuat dokumen pribadi.'),
        );
      }
      final dynamic raw = envelope['data'] ?? envelope['documents'];
      if (raw is! List) return const <EmployeeDocument>[];
      return raw
          .whereType<Map<String, dynamic>>()
          .map(EmployeeDocument.fromJson)
          .toList();
    } on EmployeeDocumentException {
      rethrow;
    } catch (_) {
      throw const EmployeeDocumentException('Gagal terhubung ke server.');
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  static Future<void> upload({
    required PlatformFile file,
    int? employeeId,
    String judul = '',
    String kategori = '',
    http.Client? client,
  }) async {
    final bool ownsClient = client == null;
    final http.Client httpClient = client ?? http.Client();
    try {
      final String? token = await AppSession.resolveToken();
      final List<int>? bytes = file.bytes ??
          ((file.path ?? '').isNotEmpty
              ? await platform_file.readFileBytes(file.path!)
              : null);
      if (bytes == null || bytes.isEmpty) {
        throw const EmployeeDocumentException('File tidak dapat dibaca.');
      }
      final http.MultipartRequest request = http.MultipartRequest(
        'POST',
        ApiConfig.uri(endpoint),
      )
        ..headers.addAll(ApiConfig.authHeadersMultipart(token))
        ..fields['action'] = 'upload'
        ..fields['judul'] = judul.trim()
        ..fields['kategori'] = kategori.trim()
        ..files.add(
          http.MultipartFile.fromBytes(
            'file',
            bytes,
            filename: file.name,
            contentType: MediaType.parse(_mime(file.name)),
          ),
        );
      if (employeeId != null && employeeId > 0) {
        request.fields['employee_id'] = '$employeeId';
      }
      final http.StreamedResponse streamed =
          await httpClient.send(request).timeout(
                const Duration(seconds: 60),
              );
      final http.Response response = await http.Response.fromStream(streamed);
      final Map<String, dynamic> envelope = _decode(response.body);
      if (response.statusCode != 200 || envelope['success'] == false) {
        throw EmployeeDocumentException(
          _message(envelope, 'Gagal mengunggah dokumen.'),
        );
      }
    } on EmployeeDocumentException {
      rethrow;
    } catch (_) {
      throw const EmployeeDocumentException('Gagal terhubung ke server.');
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  static Future<void> delete(int id, {http.Client? client}) async {
    final bool ownsClient = client == null;
    final http.Client httpClient = client ?? http.Client();
    try {
      final String? token = await AppSession.resolveToken();
      final http.Response response = await httpClient
          .post(
            ApiConfig.uri(endpoint),
            headers: ApiConfig.authHeaders(token),
            body: jsonEncode(<String, dynamic>{
              'action': 'delete',
              'id': id,
            }),
          )
          .timeout(ApiConfig.requestTimeout);
      final Map<String, dynamic> envelope = _decode(response.body);
      if (response.statusCode != 200 || envelope['success'] == false) {
        throw EmployeeDocumentException(
          _message(envelope, 'Gagal menghapus dokumen.'),
        );
      }
    } on EmployeeDocumentException {
      rethrow;
    } catch (_) {
      throw const EmployeeDocumentException('Gagal terhubung ke server.');
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  static String _mime(String nama) {
    final String ext = nama.contains('.') ? nama.split('.').last.toLowerCase() : '';
    switch (ext) {
      case 'pdf':
        return 'application/pdf';
      case 'doc':
        return 'application/msword';
      case 'docx':
        return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
      case 'xls':
        return 'application/vnd.ms-excel';
      case 'xlsx':
        return 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
      case 'ppt':
        return 'application/vnd.ms-powerpoint';
      case 'pptx':
        return 'application/vnd.openxmlformats-officedocument.presentationml.presentation';
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      case 'txt':
        return 'text/plain';
      default:
        return 'application/octet-stream';
    }
  }

  static Map<String, dynamic> _decode(String body) {
    try {
      final dynamic decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
    return <String, dynamic>{};
  }

  static String _message(Map<String, dynamic> envelope, String fallback) {
    final String message = (envelope['message'] ?? envelope['error'] ?? '')
        .toString()
        .trim();
    return message.isEmpty ? fallback : message;
  }
}
