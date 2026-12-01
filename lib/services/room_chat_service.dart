import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import 'app_session.dart';
import 'hr_ticket_service.dart';

class RoomChatException implements Exception {
  const RoomChatException(this.message);

  final String message;

  @override
  String toString() => message;
}

class ChatRoom {
  const ChatRoom({
    required this.id,
    required this.name,
    this.peerName = '',
    this.peerRole = '',
    this.peerEmployeeId,
    this.lastMessage = '',
    this.isGroup = false,
  });

  final String id;
  final String name;
  final String peerName;
  final String peerRole;
  final int? peerEmployeeId;
  final String lastMessage;
  final bool isGroup;

  factory ChatRoom.fromJson(Map<String, dynamic> json) {
    final String id = _text(json['room_id'] ?? json['id'], '');
    final bool group = json['is_group'] == true ||
        json['tipe'] == 'group' ||
        id == 'company';
    return ChatRoom(
      id: id,
      name: _text(json['room_name'] ?? json['name'] ?? json['nama'], ''),
      peerName: _text(
        json['peer_name'] ?? json['nama_lawan_bicara'] ?? json['name'],
        '',
      ),
      peerRole: _text(json['peer_role'] ?? json['role'], ''),
      peerEmployeeId: _intOrNull(
        json['peer_employee_id'] ?? json['employee_id'],
      ),
      lastMessage: _text(json['last_message'] ?? json['pesan_terakhir'], ''),
      isGroup: group,
    );
  }
}

class ChatContact {
  const ChatContact({
    required this.employeeId,
    required this.name,
    this.username = '',
    this.role = '',
    this.department = '',
  });

  final int employeeId;
  final String name;
  final String username;
  final String role;
  final String department;

  factory ChatContact.fromJson(Map<String, dynamic> json) {
    return ChatContact(
      employeeId: _intOrNull(
            json['employee_id'] ?? json['id'] ?? json['karyawan_id'],
          ) ??
          0,
      name: _text(
        json['name'] ?? json['nama'] ?? json['nama_lengkap'],
        '',
      ),
      username: _text(json['username'], ''),
      role: _text(json['role'] ?? json['jabatan'], ''),
      department: _text(json['department'] ?? json['departemen'], ''),
    );
  }

  ChatRoom toRoom() => ChatRoom(
        id: 'employee:$employeeId',
        name: name,
        peerName: name,
        peerRole: role,
        peerEmployeeId: employeeId,
      );
}

class ChatAttachment {
  const ChatAttachment({
    required this.fileName,
    required this.url,
    this.mime = '',
  });

  final String fileName;
  final String url;
  final String mime;

  bool get isImage => mime.startsWith('image/');
  bool get isVideo => mime.startsWith('video/');

  factory ChatAttachment.fromJson(Map<String, dynamic> json) {
    return ChatAttachment(
      fileName: _text(
        json['file_name'] ?? json['attachment_name'] ?? json['nama_file'],
        'lampiran',
      ),
      url: _text(
        json['url'] ?? json['attachment_url'] ?? json['file_url'] ?? json['path'],
        '',
      ),
      mime: _text(json['mime'] ?? json['attachment_mime'] ?? json['mime_type'], ''),
    );
  }
}

class ChatMessage {
  const ChatMessage({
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
  final ChatAttachment? attachment;

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    final dynamic raw = json['attachment'] ?? json['lampiran'];
    ChatAttachment? attachment;
    if (raw is Map<String, dynamic>) {
      attachment = ChatAttachment.fromJson(raw);
    } else if (_text(json['attachment_name'], '').isNotEmpty ||
        _text(json['attachment_url'], '').isNotEmpty) {
      attachment = ChatAttachment.fromJson(json);
    }
    return ChatMessage(
      id: _intOrNull(json['id'] ?? json['message_id']) ?? 0,
      message: _text(json['message'] ?? json['pesan'] ?? json['chat'], ''),
      senderName: _text(
        json['sender_name'] ?? json['nama'] ?? json['employee_name'],
        '',
      ),
      senderRole: _text(json['sender_role'] ?? json['role'], ''),
      createdAt: _text(json['created_at'], ''),
      attachment: attachment,
    );
  }
}

class RoomChatService {
  RoomChatService._();

  static const String roomsEndpoint = 'chat_rooms.php';
  static const String contactsEndpoint = 'chat_contacts.php';
  static const String messagesEndpoint = 'chat_messages.php';
  static const String sendEndpoint = 'chat_messages.php';
  static const String groupRoomId = 'company';

  static Future<List<ChatRoom>> fetchRooms({http.Client? client}) async {
    final bool ownsClient = client == null;
    final http.Client httpClient = client ?? http.Client();
    try {
      final http.Response response = await httpClient
          .get(
            ApiConfig.uri(roomsEndpoint),
            headers: await _headers(),
          )
          .timeout(ApiConfig.requestTimeout);
      if (response.statusCode != 200) {
        throw RoomChatException(
          'Gagal memuat ruang obrolan (HTTP ${response.statusCode}).',
        );
      }
      return _listOf(_payload(response.body))
          .map(ChatRoom.fromJson)
          .toList();
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  static Future<List<ChatContact>> fetchContacts({http.Client? client}) async {
    final bool ownsClient = client == null;
    final http.Client httpClient = client ?? http.Client();
    try {
      http.Response response;
      try {
        response = await httpClient
            .get(
              ApiConfig.uri(contactsEndpoint),
              headers: await _headers(),
            )
            .timeout(ApiConfig.requestTimeout);
      } catch (_) {
        response = http.Response('', 404);
      }
      if (response.statusCode != 200) {
        response = await httpClient
            .get(
              ApiConfig.uri('employees.php'),
              headers: await _headers(),
            )
            .timeout(ApiConfig.requestTimeout);
      }
      if (response.statusCode != 200) {
        throw RoomChatException(
          'Gagal memuat daftar karyawan (HTTP ${response.statusCode}).',
        );
      }
      return _listOf(_payload(response.body))
          .map(ChatContact.fromJson)
          .toList();
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  static Future<List<ChatMessage>> fetchMessages(
    String roomId, {
    http.Client? client,
  }) async {
    final bool ownsClient = client == null;
    final http.Client httpClient = client ?? http.Client();
    try {
      final Uri uri = ApiConfig.uri(messagesEndpoint).replace(
        queryParameters: <String, String>{'room_id': roomId},
      );
      final http.Response response = await httpClient
          .get(uri, headers: await _headers())
          .timeout(ApiConfig.requestTimeout);
      if (response.statusCode != 200) {
        throw RoomChatException(
          'Gagal memuat pesan (HTTP ${response.statusCode}).',
        );
      }
      return _listOf(_payload(response.body))
          .map(ChatMessage.fromJson)
          .toList();
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  static Future<ChatMessage> sendMessage(
    String roomId,
    String message, {
    http.Client? client,
  }) async {
    final bool ownsClient = client == null;
    final http.Client httpClient = client ?? http.Client();
    try {
      final http.Response response = await httpClient
          .post(
            ApiConfig.uri(sendEndpoint),
            headers: await _headers(),
            body: jsonEncode(<String, dynamic>{
              'action': 'send',
              'room_id': roomId,
              'message': message.trim(),
            }),
          )
          .timeout(ApiConfig.requestTimeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw RoomChatException(
          'Gagal mengirim pesan (HTTP ${response.statusCode}).',
        );
      }
      final dynamic payload = _payload(response.body);
      final List<Map<String, dynamic>> items = _listOf(payload);
      if (items.isNotEmpty) return ChatMessage.fromJson(items.first);
      if (payload is Map<String, dynamic>) {
        return ChatMessage.fromJson(payload);
      }
      return ChatMessage(
        id: 0,
        message: message.trim(),
        senderName: AppSession.username ?? '',
        senderRole: AppSession.role ?? '',
      );
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  static Future<ChatMessage> sendMessageWithAttachments(
    String roomId,
    String message,
    List<HrTicketUpload> attachments, {
    http.Client? client,
  }) async {
    final http.Response response = await _sendMultipart(
      fields: <String, String>{
        'action': 'send',
        'room_id': roomId,
        'message': message.trim(),
      },
      attachments: attachments,
      client: client,
    );
    final dynamic payload = _payload(response.body);
    if (payload is Map<String, dynamic>) return ChatMessage.fromJson(payload);
    return ChatMessage(
      id: 0,
      message: message.trim(),
      senderName: AppSession.username ?? '',
      senderRole: AppSession.role ?? '',
    );
  }

  static Future<http.Response> _sendMultipart({
    required Map<String, String> fields,
    required List<HrTicketUpload> attachments,
    http.Client? client,
  }) async {
    final bool ownsClient = client == null;
    final http.Client httpClient = client ?? http.Client();
    try {
      final Map<String, String> headers = <String, String>{};
      final String? token = await AppSession.resolveToken();
      if (token != null && token.trim().isNotEmpty) {
        final String bearer = 'Bearer ${token.trim()}';
        headers['Authorization'] = bearer;
        headers['X-Authorization'] = bearer;
      }
      final http.MultipartRequest request = http.MultipartRequest(
        'POST',
        ApiConfig.uri(sendEndpoint),
      )
        ..headers.addAll(headers)
        ..fields.addAll(fields);
      for (final HrTicketUpload attachment in attachments) {
        request.files.add(
          http.MultipartFile.fromBytes(
            'attachments[]',
            attachment.bytes,
            filename: attachment.name,
            contentType: _mediaType(attachment.mime),
          ),
        );
      }
      final http.StreamedResponse streamed = await httpClient
          .send(request)
          .timeout(const Duration(seconds: 30));
      final http.Response response = await http.Response.fromStream(streamed);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw RoomChatException(
          'Gagal mengirim lampiran chat (HTTP ${response.statusCode}).',
        );
      }
      return response;
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  static http.MediaType? _mediaType(String mime) {
    final List<String> parts = mime.split('/');
    if (parts.length != 2) return null;
    return http.MediaType(parts[0], parts[1]);
  }

  static Future<Map<String, String>> _headers() async =>
      ApiConfig.authHeaders(await AppSession.resolveToken());

  static dynamic _payload(String body) {
    if (body.trim().isEmpty) return null;
    final dynamic decoded;
    try {
      decoded = jsonDecode(body);
    } on FormatException {
      return null;
    }
    if (decoded is List) return decoded;
    if (decoded is Map<String, dynamic>) {
      return decoded['data'] ??
          decoded['rooms'] ??
          decoded['contacts'] ??
          decoded['employees'] ??
          decoded['messages'] ??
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

String _text(dynamic value, String fallback) {
  if (value == null) return fallback;
  final String text = value.toString().trim();
  if (text.isEmpty || text.toLowerCase() == 'null') return fallback;
  return text;
}

int? _intOrNull(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value.trim());
  return null;
}
