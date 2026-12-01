import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../config/api_config.dart';
import '../models/chat_conversation.dart';
import '../models/chat_room.dart';
import 'app_session.dart';
import 'hr_ticket_service.dart';

class RoomChatException implements Exception {
  const RoomChatException(this.message);

  final String message;

  @override
  String toString() => message;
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
      employeeId: intOrNull(
            json['employee_id'] ?? json['id'] ?? json['karyawan_id'],
          ) ??
          0,
      name: textOrFallback(
        json['name'] ?? json['nama'] ?? json['nama_lengkap'],
        '',
      ),
      username: textOrFallback(json['username'], ''),
      role: textOrFallback(json['role'] ?? json['jabatan'], ''),
      department: textOrFallback(json['department'] ?? json['departemen'], ''),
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
      fileName: textOrFallback(
        json['file_name'] ?? json['attachment_name'] ?? json['nama_file'],
        'lampiran',
      ),
      url: textOrFallback(
        json['url'] ?? json['attachment_url'] ?? json['file_url'] ?? json['path'],
        '',
      ),
      mime: textOrFallback(json['mime'] ?? json['attachment_mime'] ?? json['mime_type'], ''),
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
    } else if (textOrFallback(json['attachment_name'], '').isNotEmpty ||
        textOrFallback(json['attachment_url'], '').isNotEmpty) {
      attachment = ChatAttachment.fromJson(json);
    }
    return ChatMessage(
      id: intOrNull(json['id'] ?? json['message_id']) ?? 0,
      message: textOrFallback(json['message'] ?? json['pesan'] ?? json['chat'], ''),
      senderName: textOrFallback(
        json['sender_name'] ?? json['nama'] ?? json['employee_name'],
        '',
      ),
      senderRole: textOrFallback(json['sender_role'] ?? json['role'], ''),
      createdAt: textOrFallback(json['created_at'], ''),
      attachment: attachment,
    );
  }
}

class RoomChatService {
  RoomChatService._();

  static const String roomsEndpoint = 'chat_rooms.php';
  static const String contactsEndpoint = 'chat_contacts.php';
  static const String messagesEndpoint = 'room_chat.php';
  static const String sendEndpoint = 'room_chat.php';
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
      final dynamic payload = _payload(response.body);
      final List<Map<String, dynamic>> roomsList = <Map<String, dynamic>>[];
      if (payload is Map<String, dynamic>) {
        // Backend mengembalikan { data: { company_room, rooms, direct_rooms, peers } }
        final dynamic rooms = payload['rooms'];
        if (rooms is List) {
          roomsList.addAll(rooms.whereType<Map<String, dynamic>>());
        }
        final dynamic companyRoom = payload['company_room'];
        if (companyRoom is Map<String, dynamic>) {
          roomsList.add(Map<String, dynamic>.from(companyRoom));
        }
      } else if (payload is List) {
        roomsList.addAll(payload.whereType<Map<String, dynamic>>());
      }
      return roomsList.map(ChatRoom.fromJson).toList();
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
      dynamic payload = _payload(response.body);

      // room_chat.php mengirim format:
      // { data: { data: [ ...pesan... ], room: { ... } } }
      if (payload is Map<String, dynamic> && payload['data'] != null) {
        payload = payload['data'];
      }

      if (payload is! List) {
        return const <ChatMessage>[];
      }

      return payload
          .whereType<Map<String, dynamic>>()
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
      dynamic payload = _payload(response.body);

      // room_chat.php mengembalikan { data: { id: ..., message: ... } }
      if (payload is Map<String, dynamic> && payload['data'] != null) {
        payload = payload['data'];
      }

      if (payload is List) {
        final List<Map<String, dynamic>> items =
            payload.whereType<Map<String, dynamic>>().toList();
        if (items.isNotEmpty) return ChatMessage.fromJson(items.first);
      }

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
    dynamic payload = _payload(response.body);
    if (payload is Map<String, dynamic> && payload['data'] != null) {
      payload = payload['data'];
    }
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

  static const String _conversationsPrefKey = 'room_chat_conversations';

  static Future<String> _conversationsKey() async {
    final int? uid = await AppSession.resolveUserId();
    final String role = (await AppSession.resolveRole()) ?? 'user';
    return '${_conversationsPrefKey}_${uid ?? role}';
  }

  static Future<List<ChatConversation>> getConversations() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String raw = prefs.getString(await _conversationsKey()) ?? '[]';
      final dynamic decoded = jsonDecode(raw);
      if (decoded is! List) return const <ChatConversation>[];
      final List<ChatConversation> conversations = <ChatConversation>[];
      for (final dynamic item in decoded) {
        if (item is! Map) continue;
        try {
          conversations.add(ChatConversation.fromJson(
              Map<String, dynamic>.from(item)));
        } catch (_) {}
      }
      conversations.sort((ChatConversation a, ChatConversation b) {
        final DateTime? aTime = a.lastMessageAt;
        final DateTime? bTime = b.lastMessageAt;
        if (aTime == null && bTime == null) return 0;
        if (aTime == null) return 1;
        if (bTime == null) return -1;
        return bTime.compareTo(aTime);
      });
      return conversations;
    } catch (_) {
      return const <ChatConversation>[];
    }
  }

  static Future<void> saveConversation(ChatConversation conversation) async {
    try {
      final List<ChatConversation> existing = await getConversations();
      final int index = existing.indexWhere(
          (ChatConversation c) => c.roomId == conversation.roomId);
      final List<ChatConversation> next = <ChatConversation>[];
      if (index >= 0) {
        next.addAll(existing.take(index));
        next.add(conversation);
        next.addAll(existing.skip(index + 1));
      } else {
        next.add(conversation);
        next.addAll(existing);
      }
      await _saveConversations(next.take(30).toList());
    } catch (_) {}
  }

  static Future<void> markAsRead(String roomId) async {
    try {
      final List<ChatConversation> existing = await getConversations();
      final int index = existing.indexWhere((ChatConversation c) => c.roomId == roomId);
      if (index < 0) return;
      final ChatConversation updated = existing[index].copyWith(unreadCount: 0);
      final List<ChatConversation> next = <ChatConversation>[];
      next.addAll(existing.take(index));
      next.add(updated);
      next.addAll(existing.skip(index + 1));
      await _saveConversations(next);
    } catch (_) {}
  }

  static Future<void> incrementUnread(String roomId) async {
    try {
      final List<ChatConversation> existing = await getConversations();
      final int index = existing.indexWhere((ChatConversation c) => c.roomId == roomId);
      if (index < 0) return;
      final ChatConversation updated = existing[index].copyWith(
        unreadCount: existing[index].unreadCount + 1,
      );
      final List<ChatConversation> next = <ChatConversation>[];
      next.addAll(existing.take(index));
      next.add(updated);
      next.addAll(existing.skip(index + 1));
      await _saveConversations(next);
    } catch (_) {}
  }

  static Future<void> removeConversation(String roomId) async {
    try {
      final List<ChatConversation> existing = await getConversations();
      final List<ChatConversation> next = existing
          .where((ChatConversation c) => c.roomId != roomId)
          .toList();
      await _saveConversations(next);
    } catch (_) {}
  }

  static Future<void> _saveConversations(List<ChatConversation> conversations) async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final List<Map<String, dynamic>> data = conversations
          .map((ChatConversation c) => c.toJson())
          .toList();
      await prefs.setString(await _conversationsKey(), jsonEncode(data));
    } catch (_) {}
  }

}
