import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import 'app_session.dart';
import 'employee_request.dart';

class HrTicketUpload {
  const HrTicketUpload({
    required this.name,
    required this.bytes,
    required this.mime,
  });

  final String name;
  final List<int> bytes;
  final String mime;

  bool get isImage => mime.startsWith('image/');
  bool get isVideo => mime.startsWith('video/');
}

class HrTicketException implements Exception {
  const HrTicketException(this.message);

  final String message;

  @override
  String toString() => message;
}

const List<String> hrTicketPipeline = <String>[
  'submitted',
  'in_progress',
  'decision',
  'locked',
];

const Map<String, String> hrTicketPipelineLabels = <String, String>{
  'submitted': 'Diajukan',
  'pending': 'Diproses HR',
  'in_progress': 'Diproses HR',
  'attached': 'Diproses HR',
  'read': 'Diproses HR',
  'seen': 'Diproses HR',
  'opened': 'Diproses HR',
  'decision': 'Ditolak/Disetujui',
  'approved': 'Disetujui',
  'rejected': 'Ditolak',
  'completed': 'Disetujui',
  'locked': 'Ditolak/Disetujui',
  'closed': 'Ditolak/Disetujui',
};

/// Pipeline tiket HR: 0 Diajukan, 1 Diproses HR, 2 Ditolak/Disetujui.
int hrTicketStageIndex(String status) {
  switch (status.trim().toLowerCase()) {
    case 'approved':
    case 'rejected':
    case 'completed':
    case 'decision':
    case 'locked':
    case 'closed':
      return 2;
    default:
      // Tiket yang baru diajukan langsung masuk proses HR.
      return 1;
  }
}

String hrTicketStatusGroup(String status) {
  switch (status.trim().toLowerCase()) {
    case 'approved':
    case 'completed':
      return 'approved';
    case 'rejected':
      return 'rejected';
    case 'locked':
    case 'closed':
      return 'locked';
    case 'read':
    case 'seen':
    case 'opened':
      return 'read';
    default:
      return 'pending';
  }
}

class HrTicketAttachment {
  const HrTicketAttachment({
    required this.id,
    required this.fileName,
    required this.url,
    this.mime = '',
    this.uploadedByName = '',
    this.createdAt = '',
  });

  final int id;
  final String fileName;
  final String url;
  final String mime;
  final String uploadedByName;
  final String createdAt;

  factory HrTicketAttachment.fromJson(Map<String, dynamic> json) {
    return HrTicketAttachment(
      id: _intOf(json['id'] ?? json['attachment_id']),
      fileName: _textOf(
        json['file_name'] ?? json['nama_file'] ?? json['filename'] ?? json['name'],
        'lampiran',
      ),
      url: _textOf(json['url'] ?? json['file_url'] ?? json['path'], ''),
      mime: _textOf(json['mime'] ?? json['mime_type'] ?? json['file_mime'], ''),
      uploadedByName: _textOf(
        json['uploaded_by_name'] ?? json['uploaded_by'] ?? json['nama'],
        '',
      ),
      createdAt: _textOf(json['created_at'], ''),
    );
  }
}

class HrTicketMessage {
  const HrTicketMessage({
    required this.id,
    required this.message,
    this.senderName = '',
    this.senderRole = '',
    this.createdAt = '',
    this.attachment,
  });

  final int id;
  final String message;
  final String senderName;
  final String senderRole;
  final String createdAt;
  final HrTicketAttachment? attachment;

  factory HrTicketMessage.fromJson(Map<String, dynamic> json) {
    final dynamic rawAttachment = json['attachment'] ?? json['lampiran'];
    return HrTicketMessage(
      id: _intOf(json['id'] ?? json['message_id']),
      message: _textOf(json['message'] ?? json['pesan'] ?? json['chat'], ''),
      senderName: _textOf(
        json['sender_name'] ?? json['nama'] ?? json['employee_name'],
        '',
      ),
      senderRole: _textOf(json['sender_role'] ?? json['role'], ''),
      createdAt: _textOf(json['created_at'], ''),
      attachment: rawAttachment is Map<String, dynamic>
          ? HrTicketAttachment.fromJson(rawAttachment)
          : null,
    );
  }
}

class HrTicket {
  const HrTicket({
    required this.id,
    required this.number,
    required this.type,
    required this.reason,
    this.status = 'submitted',
    this.employeeName = '',
    this.employeeId,
    this.createdAt = '',
    this.attachments = const <HrTicketAttachment>[],
    this.adminType = '',
    this.title = '',
    this.description = '',
    this.neededDate = '',
    this.attachmentUrl = '',
    this.hrReplyNote = '',
    this.replyFileUrl = '',
    this.replyReadAt = '',
    this.hasHrReply = false,
    this.createdByRole = '',
    this.createdBy,
    this.isChatLocked = false,
    this.closedAt = '',
  });

  final int id;
  final String number;
  final String type;
  final String reason;
  final String status;
  final String employeeName;
  final int? employeeId;
  final String createdAt;
  final List<HrTicketAttachment> attachments;
  final String adminType;
  final String title;
  final String description;
  final String neededDate;
  final String attachmentUrl;
  final String hrReplyNote;
  final String replyFileUrl;
  final String replyReadAt;
  final bool hasHrReply;
  final String createdByRole;
  final int? createdBy;
  final bool isChatLocked;
  final String closedAt;

  String get statusLabel {
    if (isChatLocked || closedAt.isNotEmpty || hrTicketStatusGroup(status) == 'locked') {
      return 'Terkunci';
    }
    return hrTicketPipelineLabels[status] ?? status;
  }

  bool get isReplyRead => replyReadAt.trim().isNotEmpty;

  bool get bisaChat => !isChatLocked &&
      (status.trim().toLowerCase() == 'approved' ||
          status.trim().toLowerCase() == 'completed');

  HrTicket copyWith({
    String? status,
    String? type,
    String? reason,
    bool? isChatLocked,
    String? closedAt,
  }) {
    return HrTicket(
      id: id,
      number: number,
      type: type ?? this.type,
      reason: reason ?? this.reason,
      status: status ?? this.status,
      employeeName: employeeName,
      employeeId: employeeId,
      createdAt: createdAt,
      attachments: attachments,
      adminType: adminType,
      title: title,
      description: description,
      neededDate: neededDate,
      attachmentUrl: attachmentUrl,
      hrReplyNote: hrReplyNote,
      replyFileUrl: replyFileUrl,
      replyReadAt: replyReadAt,
      hasHrReply: hasHrReply,
      createdByRole: createdByRole,
      createdBy: createdBy,
      isChatLocked: isChatLocked ?? this.isChatLocked,
      closedAt: closedAt ?? this.closedAt,
    );
  }

  bool get hasReplyFromHr {
    if (hasHrReply) return true;
    if (createdByRole.trim().toLowerCase() == 'hr') return true;
    if (hrReplyNote.trim().isNotEmpty) return true;
    if (replyFileUrl.trim().isNotEmpty) return true;
    return const <String>{'approved', 'rejected', 'completed'}.contains(status.toLowerCase().trim());
  }

  int get stageIndex {
    if (isChatLocked || closedAt.isNotEmpty) return 3;
    return hrTicketStageIndex(status);
  }

  factory HrTicket.fromJson(Map<String, dynamic> json) {
    final dynamic rawAttachments = json['attachments'] ?? json['lampiran'];
    final List<HrTicketAttachment> attachments = rawAttachments is List
        ? rawAttachments
            .whereType<Map<String, dynamic>>()
            .map(HrTicketAttachment.fromJson)
            .toList()
        : const <HrTicketAttachment>[];
    final dynamic rawReplyAttachments = json['reply_attachments'] ?? json['balasan_lampiran'];
    final List<HrTicketAttachment> replyAttachments = rawReplyAttachments is List
        ? rawReplyAttachments
            .whereType<Map<String, dynamic>>()
            .map(HrTicketAttachment.fromJson)
            .toList()
        : const <HrTicketAttachment>[];
    final String hrReplyNote = _textOf(
      json['hr_reply_note'] ?? json['catatan_balasan_hr'] ?? json['catatan_hr'],
      '',
    );
    final String replyFileUrl = _textOf(
      json['reply_file_url'] ?? json['file_balasan_url'] ?? json['reply_url'],
      '',
    );
    final String status = _textOf(json['status'] ?? json['pipeline'], 'submitted');
    final String statusLower = status.toLowerCase();
    final String replyReadAt = _textOf(
      json['reply_read_at'] ?? json['read_at'] ?? json['seen_at'],
      const <String>{'read', 'seen', 'opened'}.contains(statusLower) ? statusLower : '',
    );
    final bool hasHrReply = json['has_hr_reply'] == true ||
        json['is_hr_reply'] == true ||
        _textOf(json['created_by_role'] ?? json['creator_role'], '').toLowerCase() == 'hr' ||
        _textOf(json['responded_at'], '').isNotEmpty ||
        hrReplyNote.trim().isNotEmpty ||
        replyFileUrl.trim().isNotEmpty ||
        replyAttachments.isNotEmpty ||
        const <String>{'approved', 'rejected', 'completed'}.contains(statusLower);
    return HrTicket(
      id: _intOf(json['id'] ?? json['ticket_id']),
      number: _textOf(
        json['ticket_number'] ?? json['nomor_tiket'] ?? json['number'],
        json['id'] != null ? 'TK-${_intOf(json['id'])}' : '-',
      ),
      type: _textOf(json['type'] ?? json['request_type'] ?? json['tipe'], '-'),
      reason: _textOf(
        json['reason'] ?? json['alasan'] ?? json['keterangan'],
        '',
      ),
      status: status,
      employeeName: _textOf(
        json['employee_name'] ?? json['nama_karyawan'] ?? json['nama'],
        '',
      ),
      employeeId: _intOrNull(json['employee_id']),
      createdAt: _textOf(json['created_at'], ''),
      attachments: attachments,
      adminType: _textOf(
        json['admin_type'] ?? json['jenis_administrasi'] ?? json['type'],
        '',
      ),
      title: _textOf(json['title'] ?? json['judul'], ''),
      description: _textOf(
        json['description'] ?? json['deskripsi'] ?? json['keterangan'],
        '',
      ),
      neededDate: _textOf(
        json['needed_date'] ?? json['tanggal_dibutuhkan'],
        '',
      ),
      attachmentUrl: _textOf(
        json['attachment_url'] ?? json['lampiran_url'] ?? json['file_url'],
        '',
      ),
      hrReplyNote: hrReplyNote,
      replyFileUrl: replyFileUrl,
      replyReadAt: replyReadAt,
      hasHrReply: hasHrReply,
      createdByRole: _textOf(json['created_by_role'] ?? json['creator_role'], '').toLowerCase(),
      createdBy: _intOrNull(json['created_by']),
      isChatLocked: json['chat_locked'] == true ||
          json['is_chat_locked'] == true ||
          json['chat_locked'] == 1 ||
          statusLower == 'locked' ||
          statusLower == 'closed',
      closedAt: _textOf(json['closed_at'], ''),
    );
  }
}

class HrTicketDetail {
  const HrTicketDetail({
    required this.ticket,
    this.messages = const <HrTicketMessage>[],
    this.attachments = const <HrTicketAttachment>[],
  });

  final HrTicket ticket;
  final List<HrTicketMessage> messages;
  final List<HrTicketAttachment> attachments;
}

class HrTicketService {
  HrTicketService._();

  static const String listEndpoint = 'hr_tickets.php';
  static const String detailEndpoint = 'hr_tickets.php';
  static const String createEndpoint = 'hr_tickets.php';
  static const String statusEndpoint = 'hr_tickets.php';
  static const String chatEndpoint = 'hr_tickets.php';
  static const String attachEndpoint = 'hr_tickets.php';

  static Future<List<HrTicket>> fetchTickets({
    http.Client? client,
    bool allScope = false,
  }) async {
    final bool ownsClient = client == null;
    final http.Client httpClient = client ?? http.Client();
    try {
      final Uri uri = EmployeeRequest.hrTicketsUri(allScope: allScope);
      final http.Response response = await httpClient
          .get(uri, headers: await _headers())
          .timeout(ApiConfig.requestTimeout);
      if (response.statusCode != 200) {
        throw HrTicketException(
          'Gagal memuat tiket HR (HTTP ${response.statusCode}).',
        );
      }
      return parseTickets(response.body);
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  static List<HrTicket> parseTickets(String body) {
    final dynamic raw = _payload(body);
    if (raw is! List) return const <HrTicket>[];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(HrTicket.fromJson)
        .toList();
  }

  static Future<HrTicketDetail> fetchDetail(
    int ticketId, {
    http.Client? client,
  }) async {
    final bool ownsClient = client == null;
    final http.Client httpClient = client ?? http.Client();
    try {
      final Uri uri = ApiConfig.uri(detailEndpoint).replace(
        queryParameters: <String, String>{'ticket_id': '$ticketId'},
      );
      final http.Response response = await httpClient
          .get(uri, headers: await _headers())
          .timeout(ApiConfig.requestTimeout);
      if (response.statusCode != 200) {
        throw HrTicketException(
          'Gagal memuat detail tiket (HTTP ${response.statusCode}).',
        );
      }
      return parseDetail(response.body);
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  static HrTicketDetail parseDetail(String body) {
    final dynamic decoded = _decoded(body);
    Map<String, dynamic> envelope =
        decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
    final dynamic data = envelope['data'] ?? envelope['ticket'];
    if (data is Map<String, dynamic>) {
      envelope = data;
    }
    final HrTicket ticket = HrTicket.fromJson(
      envelope['ticket'] is Map<String, dynamic>
          ? envelope['ticket'] as Map<String, dynamic>
          : envelope,
    );
    final List<HrTicketMessage> messages = _listOf(
      envelope['messages'] ?? envelope['chat'],
    )
        .map(HrTicketMessage.fromJson)
        .toList();
    final List<HrTicketAttachment> attachments = _listOf(
      envelope['attachments'] ?? envelope['lampiran'],
    )
        .map(HrTicketAttachment.fromJson)
        .toList();
    return HrTicketDetail(
      ticket: ticket,
      messages: messages,
      attachments: attachments,
    );
  }

  static Future<HrTicket> createTicket({
    required String type,
    required String reason,
    http.Client? client,
  }) async {
    final bool ownsClient = client == null;
    final http.Client httpClient = client ?? http.Client();
    try {
      final http.Response response = await httpClient
          .post(
            ApiConfig.uri(createEndpoint),
            headers: await _headers(),
            body: jsonEncode(<String, dynamic>{
              'type': type,
              'request_type': type,
              'reason': reason.trim(),
              'alasan': reason.trim(),
              'employee_id': AppSession.getEmployeeId(),
            }),
          )
          .timeout(ApiConfig.requestTimeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        String msg = 'Gagal membuat tiket (HTTP ${response.statusCode}).';
        try {
          final dynamic decoded = jsonDecode(response.body);
          if (decoded is Map<String, dynamic>) {
            final String m = (decoded['message'] ?? decoded['error'] ?? '')
                .toString()
                .trim();
            if (m.isNotEmpty) msg = m;
          }
        } catch (_) {}
        throw HrTicketException(msg);
      }
      final dynamic payload = _payload(response.body);
      if (payload is Map<String, dynamic>) return HrTicket.fromJson(payload);
      return HrTicket(
        id: 0,
        number: '-',
        type: type,
        reason: reason.trim(),
      );
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  static Future<void> markRead(int ticketId, {http.Client? client}) async {
    final http.Client effective = client ?? http.Client();
    try {
      final String? token = await AppSession.resolveToken();
      final Map<String, String> headers = ApiConfig.authHeaders(token);
      final Uri uri = ApiConfig.uri(listEndpoint);
      final Map<String, dynamic> payload = <String, dynamic>{
        'action': 'mark_read',
        'id': ticketId,
        'ticket_id': ticketId,
      };
      final http.Response response = await effective
          .post(uri, headers: headers, body: jsonEncode(payload))
          .timeout(const Duration(seconds: 20));
      dynamic decoded;
      try {
        decoded = response.body.isEmpty ? null : jsonDecode(response.body);
      } catch (_) {
        decoded = null;
      }
      String message =
          'Gagal menandai surat sebagai dibaca (HTTP ${response.statusCode}).';
      bool ok = response.statusCode >= 200 && response.statusCode < 300;
      if (decoded is Map<String, dynamic>) {
        message = _textOf(decoded['message'] ?? decoded['error'], message);
        final dynamic rawSuccess = decoded['success'];
        final bool? success = rawSuccess is bool
            ? rawSuccess
            : (rawSuccess is num
                ? rawSuccess != 0
                : (rawSuccess is String
                    ? (rawSuccess.toLowerCase() == 'true' ||
                        rawSuccess == '1' ||
                        rawSuccess.toLowerCase() == 'ok')
                    : null));
        final String status = _textOf(decoded['status'], '').toLowerCase();
        if (success == false ||
            status == 'error' ||
            status == 'fail' ||
            status == 'failed') {
          ok = false;
        } else if (success == true || status == 'ok' || status == 'success') {
          ok = true;
        }
      }
      if (!ok) {
        throw Exception(message);
      }
    } finally {
      if (client == null) {
        effective.close();
      }
    }
  }

  static Future<void> updateStatus(
    int ticketId,
    String status, {
    http.Client? client,
  }) async {
    final bool ownsClient = client == null;
    final http.Client httpClient = client ?? http.Client();
    try {
      final http.Response response = await httpClient
          .post(
            ApiConfig.uri(statusEndpoint),
            headers: await _headers(),
            body: jsonEncode(<String, dynamic>{
              'action': 'update_status',
              'ticket_id': ticketId,
              'status': status,
            }),
          )
          .timeout(ApiConfig.requestTimeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        String msg = 'Gagal mengubah pipeline tiket (HTTP ${response.statusCode}).';
        try {
          final dynamic d = jsonDecode(response.body);
          if (d is Map<String, dynamic>) {
            final String m = (d['message'] ?? d['error'] ?? '').toString().trim();
            if (m.isNotEmpty) msg = m;
          }
        } catch (_) {}
        throw HrTicketException(msg);
      }
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  static Future<void> closeTicket(
    int ticketId, {
    http.Client? client,
  }) async {
    final bool ownsClient = client == null;
    final http.Client httpClient = client ?? http.Client();
    try {
      final http.Response response = await httpClient
          .post(
            ApiConfig.uri(statusEndpoint),
            headers: await _headers(),
            body: jsonEncode(<String, dynamic>{
              'action': 'close',
              'ticket_id': ticketId,
              'id': ticketId,
            }),
          )
          .timeout(ApiConfig.requestTimeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        String msg = 'Gagal menutup tiket (HTTP ${response.statusCode}).';
        try {
          final dynamic d = jsonDecode(response.body);
          if (d is Map<String, dynamic>) {
            final String m = (d['message'] ?? d['error'] ?? '').toString().trim();
            if (m.isNotEmpty) msg = m;
          }
        } catch (_) {}
        throw HrTicketException(
          pesanAman(msg, fallback: 'Gagal menutup tiket.'),
        );
      }
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  static bool adalahLampiranFoto(HrTicketUpload upload) =>
      upload.mime.trim().toLowerCase().startsWith('image/');

  static void pastikanLampiranFoto(List<HrTicketUpload> uploads) {
    for (final HrTicketUpload upload in uploads) {
      if (!adalahLampiranFoto(upload)) {
        throw const HrTicketException(
          'Lampiran tiket hanya boleh foto (JPG, PNG, WEBP).',
        );
      }
    }
  }

  static Future<void> updateType(
    int ticketId,
    String type, {
    http.Client? client,
  }) async {
    final bool ownsClient = client == null;
    final http.Client httpClient = client ?? http.Client();
    try {
      final http.Response response = await httpClient
          .post(
            ApiConfig.uri(listEndpoint),
            headers: await _headers(),
            body: jsonEncode(<String, dynamic>{
              'action': 'update_type',
              'ticket_id': ticketId,
              'request_type': type.trim(),
              'type': type.trim(),
            }),
          )
          .timeout(ApiConfig.requestTimeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HrTicketException(
          'Gagal mengubah jenis request tiket (HTTP ${response.statusCode}).',
        );
      }
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  static Future<HrTicketMessage> sendMessage(
    int ticketId,
    String message, {
    http.Client? client,
  }) async {
    final bool ownsClient = client == null;
    final http.Client httpClient = client ?? http.Client();
    try {
      final http.Response response = await httpClient
          .post(
            ApiConfig.uri(chatEndpoint),
            headers: await _headers(),
            body: jsonEncode(<String, dynamic>{
              'action': 'send_message',
              'ticket_id': ticketId,
              'message': message.trim(),
            }),
          )
          .timeout(ApiConfig.requestTimeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        String msg = 'Gagal mengirim pesan (HTTP ${response.statusCode}).';
        try {
          final dynamic d = jsonDecode(response.body);
          if (d is Map<String, dynamic>) {
            final String m = (d['message'] ?? d['error'] ?? '').toString().trim();
            if (m.isNotEmpty) msg = m;
          }
        } catch (_) {}
        throw HrTicketException(
          pesanAman(msg, fallback: 'Gagal mengirim pesan.'),
        );
      }
      final dynamic payload = _payload(response.body);
      if (payload is Map<String, dynamic>) {
        return HrTicketMessage.fromJson(payload);
      }
      return HrTicketMessage(
        id: 0,
        message: message.trim(),
        senderName: AppSession.username ?? '',
        senderRole: AppSession.role ?? '',
      );
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  static Future<HrTicketAttachment> attachFile({
    required int ticketId,
    required String fileName,
    required String mime,
    required String dataUrl,
    http.Client? client,
  }) async {
    if (!mime.trim().toLowerCase().startsWith('image/')) {
      throw const HrTicketException(
        'Lampiran tiket hanya boleh foto (JPG, PNG, WEBP).',
      );
    }
    final bool ownsClient = client == null;
    final http.Client httpClient = client ?? http.Client();
    try {
      final http.Response response = await httpClient
          .post(
            ApiConfig.uri(attachEndpoint),
            headers: await _headers(),
            body: jsonEncode(<String, dynamic>{
              'action': 'attach',
              'ticket_id': ticketId,
              'file_name': fileName,
              'mime': mime,
              'file': dataUrl,
              'attachment': dataUrl,
            }),
          )
          .timeout(const Duration(seconds: 30));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        String msg = 'Gagal mengunggah lampiran (HTTP ${response.statusCode}).';
        try {
          final dynamic d = jsonDecode(response.body);
          if (d is Map<String, dynamic>) {
            final String m = (d['message'] ?? d['error'] ?? '').toString().trim();
            if (m.isNotEmpty) msg = m;
          }
        } catch (_) {}
        throw HrTicketException(msg);
      }
      final dynamic payload = _payload(response.body);
      if (payload is Map<String, dynamic>) {
        return HrTicketAttachment.fromJson(payload);
      }
      return HrTicketAttachment(id: 0, fileName: fileName, url: dataUrl, mime: mime);
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  static String mimeFromExtension(String extension) {
    switch (extension.trim().toLowerCase()) {
      case 'pdf':
        return 'application/pdf';
      case 'png':
        return 'image/png';
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      case 'webp':
        return 'image/webp';
      case 'mp4':
        return 'video/mp4';
      case 'mov':
        return 'video/quicktime';
      case 'mkv':
        return 'video/x-matroska';
      case 'doc':
        return 'application/msword';
      case 'docx':
        return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
      case 'xls':
        return 'application/vnd.ms-excel';
      case 'xlsx':
        return 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
      default:
        return 'application/octet-stream';
    }
  }

  static Future<HrTicket> createTicketWithAttachments({
    required String type,
    required String reason,
    required List<HrTicketUpload> attachments,
    http.Client? client,
    int? employeeId,
    String? nomorSurat,
    String? tanggalEfektif,
    String? title,
  }) async {
    pastikanLampiranFoto(attachments);
    final String trimmedReason = reason.trim();
    final String resolvedTitle = (title ?? '').trim().isNotEmpty ? title!.trim() : type.trim();
    final Map<String, String> fields = <String, String>{
      'action': 'create',
      'type': type,
      'request_type': type,
      'admin_type': type.trim(),
      'title': resolvedTitle,
      'reason': trimmedReason,
      'alasan': trimmedReason,
      'description': trimmedReason,
    };
    final int? targetEmployeeId = employeeId ?? AppSession.getEmployeeId();
    if (targetEmployeeId != null) fields['employee_id'] = '$targetEmployeeId';
    if (nomorSurat != null && nomorSurat.trim().isNotEmpty) {
      fields['nomor_surat'] = nomorSurat.trim();
    }
    if (tanggalEfektif != null && tanggalEfektif.trim().isNotEmpty) {
      fields['tanggal_efektif'] = tanggalEfektif.trim();
      fields['needed_date'] = tanggalEfektif.trim();
    }
    final http.Response response = await _sendMultipart(
      endpoint: listEndpoint,
      fields: fields,
      attachments: attachments,
      client: client,
    );
    final dynamic payload = _payload(response.body);
    if (payload is Map<String, dynamic>) return HrTicket.fromJson(payload);
    return HrTicket(id: 0, number: '-', type: type, reason: trimmedReason);
  }

  static Future<HrTicketMessage> sendMessageWithAttachments({
    required int ticketId,
    required String message,
    required List<HrTicketUpload> attachments,
    http.Client? client,
  }) async {
    pastikanLampiranFoto(attachments);
    final http.Response response = await _sendMultipart(
      endpoint: listEndpoint,
      fields: <String, String>{
        'action': 'send_message',
        'ticket_id': '$ticketId',
        'message': message.trim(),
      },
      attachments: attachments,
      client: client,
    );
    final dynamic payload = _payload(response.body);
    if (payload is Map<String, dynamic>) {
      return HrTicketMessage.fromJson(payload);
    }
    return HrTicketMessage(
      id: 0,
      message: message.trim(),
      senderName: AppSession.username ?? '',
      senderRole: AppSession.role ?? '',
    );
  }

  /// Pengajuan administrasi: POST multipart ke hr_tickets.php dengan
  /// admin_type, title, description, needed_date, dan attachment opsional.
  static Future<void> createAdminTicket({
    required String adminType,
    required String title,
    required String description,
    String? neededDate,
    HrTicketUpload? attachment,
    http.Client? client,
  }) async {
    pastikanLampiranFoto(<HrTicketUpload>[?attachment]);
    await _sendMultipartTo(
      uri: EmployeeRequest.hrTicketsUri(),
      fields: EmployeeRequest.hrTicketCreateFields(
        adminType: adminType,
        title: title,
        description: description,
        neededDate: neededDate,
      ),
      fileField: EmployeeRequest.hrTicketCreateFileField,
      attachments: <HrTicketUpload>[?attachment],
      client: client,
    );
  }

  /// Balasan HR: POST multipart ke hr_tickets.php dengan id, status
  /// (approved/rejected), hr_reply_note, dan reply_file opsional.
  static Future<void> replyAdminTicket({
    required int id,
    required String status,
    required String hrReplyNote,
    HrTicketUpload? replyFile,
    http.Client? client,
  }) async {
    pastikanLampiranFoto(<HrTicketUpload>[?replyFile]);
    await _sendMultipartTo(
      uri: EmployeeRequest.hrTicketsUri(),
      fields: EmployeeRequest.hrTicketReplyFields(
        id: id,
        status: status,
        hrReplyNote: hrReplyNote,
      ),
      fileField: EmployeeRequest.hrTicketReplyFileField,
      attachments: <HrTicketUpload>[?replyFile],
      client: client,
    );
  }

  static Future<http.Response> _sendMultipart({
    required String endpoint,
    required Map<String, String> fields,
    required List<HrTicketUpload> attachments,
    http.Client? client,
  }) {
    return _sendMultipartTo(
      uri: ApiConfig.uri(endpoint),
      fields: fields,
      fileField: 'attachments[]',
      attachments: attachments,
      client: client,
    );
  }

  /// Pesan server yang layak ditampilkan ke pengguna.
  ///
  /// Detail teknis (SQL, exception, nama driver database) tidak boleh bocor ke
  /// UI; pesan seperti itu diganti dengan pesan yang ramah.
  static String pesanAman(
    String message, {
    String fallback = 'Terjadi kesalahan. Silakan coba lagi.',
  }) {
    final String text = message.trim();
    if (text.isEmpty) return fallback;
    final String lower = text.toLowerCase();
    const List<String> penandaTeknis = <String>[
      'sqlstate',
      'sqlite',
      'sqllite',
      'sqflite',
      'pdo',
      'mysql',
      'postgres',
      'syntax error',
      'stack trace',
      'exception',
      'undefined',
      'no such table',
      'no such column',
      'column not found',
      'database',
      'driver',
      'failed to connect',
    ];
    if (penandaTeknis.any(lower.contains)) {
      debugPrint('Pesan teknis tiket HR disembunyikan: $text');
      return 'Terjadi kesalahan pada server tiket. '
          'Silakan coba lagi atau hubungi HR.';
    }
    return text;
  }

  static bool pesanMenunjukkanSukses(String pesan) {
    final String p = pesan.toLowerCase().trim();
    if (p.isEmpty) return false;
    if (p.contains('gagal') || p.contains('error')) return false;
    return p.contains('berhasil') ||
        p.contains('terkirim') ||
        p.contains('sukses') ||
        p.contains('diterima') ||
        p.contains('created') ||
        p.contains('success');
  }

  static Future<http.Response> _sendMultipartTo({
    required Uri uri,
    required Map<String, String> fields,
    required String fileField,
    required List<HrTicketUpload> attachments,
    http.Client? client,
  }) async {
    final bool ownsClient = client == null;
    final http.Client httpClient = client ?? http.Client();
    try {
      final String? token = await AppSession.resolveToken();
      final http.MultipartRequest request = http.MultipartRequest('POST', uri)
        ..headers.addAll(ApiConfig.authHeadersMultipart(token))
        ..fields.addAll(fields);
      for (final HrTicketUpload attachment in attachments) {
        final PlatformFile pf = PlatformFile(
          name: attachment.name,
          size: attachment.bytes.length,
          bytes: Uint8List.fromList(attachment.bytes),
        );
        await EmployeeRequest.attachPlatformFile(
          request,
          pf,
          fieldNames: <String>[fileField.endsWith('[]') ? fileField : '$fileField[]'],
        );
      }
      final http.StreamedResponse streamed = await httpClient
          .send(request)
          .timeout(const Duration(seconds: 30));
      final http.Response response = await http.Response.fromStream(streamed);
      dynamic decoded;
      try {
        decoded = jsonDecode(response.body);
      } catch (_) {
        decoded = null;
      }
      final Map<String, dynamic> d =
          decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
      final String serverMsg =
          (d['message'] ?? d['error'] ?? '').toString().trim();
      final dynamic statusRaw = d['status'];
      final bool statusOk = statusRaw == true ||
          statusRaw == 1 ||
          statusRaw?.toString().toLowerCase() == 'true' ||
          statusRaw?.toString().toLowerCase() == 'success' ||
          statusRaw?.toString().toLowerCase() == 'ok';
      final bool statusGagal = statusRaw != null && !statusOk;
      final bool suksesEksplisit = d['success'] == true;
      final bool pesanSukses = pesanMenunjukkanSukses(serverMsg);
      final bool ok = (response.statusCode >= 200 && response.statusCode < 300) &&
          (!statusGagal || suksesEksplisit || pesanSukses);
      if (!ok) {
        throw HrTicketException(
          pesanAman(
            serverMsg,
            fallback: 'Gagal mengirim tiket (HTTP ${response.statusCode}).',
          ),
        );
      }
      return response;
    } finally {
      if (ownsClient) httpClient.close();
    }
  }



  static Future<Map<String, String>> _headers() async =>
      ApiConfig.authHeaders(await AppSession.resolveToken());

  static dynamic _decoded(String body) {
    if (body.trim().isEmpty) return null;
    try {
      return jsonDecode(body);
    } on FormatException {
      return null;
    }
  }

  static dynamic _payload(String body) {
    final dynamic decoded = _decoded(body);
    if (decoded is List) return decoded;
    if (decoded is Map<String, dynamic>) {
      return decoded['data'] ??
          decoded['tickets'] ??
          decoded['result'] ??
          decoded['items'] ??
          decoded;
    }
    return null;
  }

  static List<Map<String, dynamic>> _listOf(dynamic raw) {
    if (raw is! List) return const <Map<String, dynamic>>[];
    return raw.whereType<Map<String, dynamic>>().toList();
  }

}

String _textOf(dynamic value, String fallback) {
  if (value == null) return fallback;
  final String text = value.toString().trim();
  if (text.isEmpty || text.toLowerCase() == 'null') return fallback;
  return text;
}

int _intOf(dynamic value) => _intOrNull(value) ?? 0;

int? _intOrNull(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value.trim());
  return null;
}




