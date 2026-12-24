import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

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
    required this.resignStartDate,
    required this.resignDate,
    required this.attachment,
    required this.attachmentName,
    required this.status,
    required this.leaderNote,
    required this.leaderReviewedAt,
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
  final String resignStartDate;
  final String resignDate;
  final String attachment;
  final String attachmentName;
  final String status;
  final String leaderNote;
  final String leaderReviewedAt;
  final String reviewNote;
  final String reviewedAt;
  final String createdAt;

  bool get isPendingLeader => status == 'pending_leader';
  bool get isWaitingHr => status == 'pending';
  bool get isPending => isPendingLeader || isWaitingHr;
  bool get isApproved => status == 'approved';
  bool get isRejected => status == 'rejected';
  bool get isCancelled => status == 'cancelled';
  bool get hasAttachment => attachment.trim().isNotEmpty;

  String get statusLabel {
    switch (status) {
      case 'pending_leader':
        return 'Menunggu Head/Atasan Divisi';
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

  String get periodeLabel {
    final String mulai = resignStartDate.trim();
    final String akhir = resignDate.trim();
    if (mulai.isEmpty && akhir.isEmpty) return '-';
    if (mulai.isEmpty || mulai == akhir) return akhir;
    return '$mulai s/d $akhir';
  }

  String get attachmentUrl =>
      attachment.isEmpty ? '' : ApiConfig.resolveFileUrl(attachment);

  String get attachmentLabel {
    final String nama = attachmentName.trim();
    if (nama.isNotEmpty) return nama;
    final String path = attachment.trim();
    if (path.isEmpty) return '';
    return path.split('/').last;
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
      resignStartDate: _text(json['resign_start_date']),
      resignDate: _text(json['resign_date']),
      attachment: _text(json['attachment']),
      attachmentName: _text(json['attachment_name']),
      status: _text(json['status']).toLowerCase(),
      leaderNote: _text(json['leader_note']),
      leaderReviewedAt: _text(json['leader_reviewed_at']),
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
    Map<String, String>? query,
    http.Client? client,
  }) async {
    final http.Client httpClient = client ?? http.Client();
    final bool ownsClient = client == null;
    try {
      final String? token = await AppSession.resolveToken();
      Uri uri = ApiConfig.uri(endpoint);
      if (query != null && query.isNotEmpty) {
        uri = uri.replace(
          queryParameters: <String, String>{
            ...uri.queryParameters,
            ...query,
          },
        );
      }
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
      return _parseResponse(response);
    } on ResignServiceException {
      rethrow;
    } catch (_) {
      throw const ResignServiceException('Gagal terhubung ke server.');
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  static Map<String, dynamic> _parseResponse(http.Response response) {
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
  }

  static Future<ResignListResult> fetch({
    http.Client? client,
    bool onlyMine = false,
  }) async {
    final Map<String, dynamic> envelope = await _request(
      client: client,
      query: onlyMine ? <String, String>{'scope': 'me'} : null,
    );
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
    String resignStartDate = '',
    int? employeeId,
    List<int>? attachmentBytes,
    String attachmentName = '',
    String? attachmentMime,
    http.Client? client,
  }) async {
    final List<int>? bytes = attachmentBytes;
    if (bytes != null && bytes.isNotEmpty) {
      await _createMultipart(
        reason: reason,
        resignStartDate: resignStartDate,
        resignDate: resignDate,
        employeeId: employeeId,
        attachmentBytes: bytes,
        attachmentName: attachmentName,
        attachmentMime: attachmentMime,
        client: client,
      );
      return;
    }
    await _request(
      method: 'POST',
      client: client,
      body: <String, dynamic>{
        'action': 'create',
        'reason': reason,
        if (resignStartDate.trim().isNotEmpty)
          'resign_start_date': resignStartDate.trim(),
        'resign_date': resignDate,
        if (employeeId != null && employeeId > 0) 'employee_id': employeeId,
      },
    );
  }

  static Future<void> _createMultipart({
    required String reason,
    required String resignStartDate,
    required String resignDate,
    required int? employeeId,
    required List<int> attachmentBytes,
    required String attachmentName,
    required String? attachmentMime,
    required http.Client? client,
  }) async {
    final http.Client httpClient = client ?? http.Client();
    final bool ownsClient = client == null;
    try {
      final String? token = await AppSession.resolveToken();
      final String nama = attachmentName.trim().isEmpty
          ? 'surat_resign'
          : attachmentName.trim();
      final String mime = (attachmentMime ?? '').trim().isEmpty
          ? _mimeDariNama(nama)
          : attachmentMime!.trim();
      final http.MultipartRequest request = http.MultipartRequest(
        'POST',
        ApiConfig.uri(endpoint),
      )
        ..headers.addAll(ApiConfig.authHeadersMultipart(token))
        ..fields['action'] = 'create'
        ..fields['reason'] = reason
        ..fields['resign_date'] = resignDate
        ..files.add(
          http.MultipartFile.fromBytes(
            'attachment',
            attachmentBytes,
            filename: nama,
            contentType: MediaType.parse(mime),
          ),
        );
      if (resignStartDate.trim().isNotEmpty) {
        request.fields['resign_start_date'] = resignStartDate.trim();
      }
      if (employeeId != null && employeeId > 0) {
        request.fields['employee_id'] = employeeId.toString();
      }
      final http.StreamedResponse streamed =
          await httpClient.send(request).timeout(ApiConfig.requestTimeout);
      final http.Response response = await http.Response.fromStream(streamed);
      _parseResponse(response);
    } on ResignServiceException {
      rethrow;
    } catch (_) {
      throw const ResignServiceException('Gagal terhubung ke server.');
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  static String _mimeDariNama(String nama) {
    final String ext = nama.contains('.')
        ? nama.split('.').last.toLowerCase()
        : '';
    switch (ext) {
      case 'pdf':
        return 'application/pdf';
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      default:
        return 'image/jpeg';
    }
  }

  static Future<void> cancel(int id, {http.Client? client}) async {
    await _request(
      method: 'POST',
      client: client,
      body: <String, dynamic>{'action': 'cancel', 'id': id},
    );
  }

  /// Persetujuan tahap Head/Atasan Divisi. Jika disetujui, pengajuan diteruskan ke HR.
  static Future<void> leaderReview({
    required int id,
    required bool approve,
    String note = '',
    http.Client? client,
  }) async {
    await _request(
      method: 'POST',
      client: client,
      body: <String, dynamic>{
        'action': 'leader_review',
        'id': id,
        'status': approve ? 'pending' : 'rejected',
        'note': note,
      },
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
