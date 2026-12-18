import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import 'app_session.dart';

class ResignServiceException implements Exception {
  const ResignServiceException(this.message);

  final String message;

  @override
  String toString() => message;
}

class ResignRequest {
  const ResignRequest({
    required this.id,
    required this.employeeId,
    required this.userId,
    required this.namaLengkap,
    required this.username,
    required this.nik,
    required this.departmentName,
    required this.reason,
    required this.resignDate,
    required this.status,
    required this.reviewNote,
    required this.reviewedAt,
    required this.createdAt,
  });

  final int id;
  final int employeeId;
  final int userId;
  final String namaLengkap;
  final String username;
  final String nik;
  final String departmentName;
  final String reason;
  final String resignDate;
  final String status;
  final String reviewNote;
  final String reviewedAt;
  final String createdAt;

  bool get isPending => status == 'pending';
  bool get isApproved => status == 'approved';
  bool get isRejected => status == 'rejected';
  bool get isCancelled => status == 'cancelled';

  String get statusLabel {
    switch (status) {
      case 'approved':
        return 'Disetujui';
      case 'rejected':
        return 'Ditolak';
      case 'cancelled':
        return 'Dibatalkan';
      default:
        return 'Menunggu HR';
    }
  }

  String get namaTampil =>
      namaLengkap.trim().isNotEmpty ? namaLengkap : username;

  factory ResignRequest.fromJson(Map<String, dynamic> json) {
    return ResignRequest(
      id: _int(json['id']),
      employeeId: _int(json['employee_id']),
      userId: _int(json['user_id']),
      namaLengkap: _text(json['nama_lengkap']),
      username: _text(json['username']),
      nik: _text(json['nik']),
      departmentName: _text(json['department_name']),
      reason: _text(json['reason']),
      resignDate: _text(json['resign_date']),
      status: _text(json['status']).toLowerCase(),
      reviewNote: _text(json['review_note']),
      reviewedAt: _text(json['reviewed_at']),
      createdAt: _text(json['created_at']),
    );
  }

  static int _int(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString().trim() ?? '') ?? 0;
  }

  static String _text(dynamic value) {
    if (value == null) return '';
    final String text = value.toString().trim();
    return text.toLowerCase() == 'null' ? '' : text;
  }
}

class ResignListResult {
  const ResignListResult({required this.items, required this.pending});

  final List<ResignRequest> items;
  final int pending;
}

class ResignService {
  const ResignService._();

  static const String endpoint = 'resign_requests.php';

  static Future<Map<String, dynamic>> _request({
    String method = 'GET',
    Map<String, dynamic>? body,
    http.Client? client,
  }) async {
    final http.Client httpClient = client ?? http.Client();
    final bool ownsClient = client == null;
    try {
      final String? token = await AppSession.resolveToken();
      final Uri uri = ApiConfig.uri(endpoint);
      final http.Response response;
      if (method == 'POST') {
        response = await httpClient
            .post(
              uri,
              headers: ApiConfig.authHeaders(token),
              body: jsonEncode(body ?? const <String, dynamic>{}),
            )
            .timeout(ApiConfig.requestTimeout);
      } else {
        response = await httpClient
            .get(uri, headers: ApiConfig.authHeaders(token))
            .timeout(ApiConfig.requestTimeout);
      }

      dynamic decoded;
      try {
        decoded = jsonDecode(response.body);
      } on FormatException {
        decoded = null;
      }
      final Map<String, dynamic> envelope = decoded is Map<String, dynamic>
          ? decoded
          : <String, dynamic>{};
      final String message = _text(envelope['message']);
      final bool sukses = response.statusCode >= 200 &&
          response.statusCode < 300 &&
          envelope['success'] != false;
      if (!sukses) {
        throw ResignServiceException(
          message.isNotEmpty
              ? message
              : 'Gagal memproses pengajuan resign (HTTP ${response.statusCode}).',
        );
      }
      return envelope;
    } on ResignServiceException {
      rethrow;
    } catch (_) {
      throw const ResignServiceException('Gagal terhubung ke server.');
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  static Future<ResignListResult> fetch({http.Client? client}) async {
    final Map<String, dynamic> envelope = await _request(client: client);
    final dynamic raw = envelope['data'];
    final List<ResignRequest> items = raw is List
        ? raw
            .whereType<Map<String, dynamic>>()
            .map(ResignRequest.fromJson)
            .toList()
        : const <ResignRequest>[];
    final Map<String, dynamic> summary =
        envelope['summary'] is Map<String, dynamic>
            ? envelope['summary'] as Map<String, dynamic>
            : const <String, dynamic>{};
    final int pending = summary['pending'] is num
        ? (summary['pending'] as num).toInt()
        : items.where((ResignRequest item) => item.isPending).length;
    return ResignListResult(items: items, pending: pending);
  }

  static Future<void> create({
    required String reason,
    required String resignDate,
    http.Client? client,
  }) async {
    await _request(
      method: 'POST',
      client: client,
      body: <String, dynamic>{
        'action': 'create',
        'reason': reason,
        'resign_date': resignDate,
      },
    );
  }

  static Future<void> cancel(int id, {http.Client? client}) async {
    await _request(
      method: 'POST',
      client: client,
      body: <String, dynamic>{'action': 'cancel', 'id': id},
    );
  }

  static Future<void> review({
    required int id,
    required bool approve,
    String note = '',
    http.Client? client,
  }) async {
    await _request(
      method: 'POST',
      client: client,
      body: <String, dynamic>{
        'action': 'review',
        'id': id,
        'status': approve ? 'approved' : 'rejected',
        'note': note,
      },
    );
  }

  static Future<void> reactivate(int employeeId, {http.Client? client}) async {
    await _request(
      method: 'POST',
      client: client,
      body: <String, dynamic>{
        'action': 'reactivate',
        'employee_id': employeeId,
      },
    );
  }

  static String _text(dynamic value) {
    if (value == null) return '';
    final String text = value.toString().trim();
    return text.toLowerCase() == 'null' ? '' : text;
  }
}
