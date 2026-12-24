import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../config/api_config.dart';
import '../models/chat_conversation.dart';
import '../models/chat_room.dart';
import 'app_session.dart';
import 'employee_request.dart';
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
    int? userId,
  }) : userId = userId ?? employeeId;

  final int employeeId;
  final int userId;
  final String name;
  final String username;
  final String role;
  final String department;

  factory ChatContact.fromJson(Map<dynamic, dynamic> raw) {
    final Map<String, dynamic> json = Map<String, dynamic>.from(raw);
    final int employeeId = intOrNull(
          json['employee_id'] ?? json['karyawan_id'] ?? json['id'],
        ) ??
        0;
    final int userId = intOrNull(
          json['user_id'] ?? json['id'] ?? json['employee_id'],
        ) ??
        employeeId;
    return ChatContact(
      employeeId: employeeId,
      userId: userId,
      name: textOrFallback(
        json['name'] ?? json['nama'] ?? json['nama_lengkap'] ?? json['full_name'],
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

  factory ChatAttachment.fromJson(Map<dynamic, dynamic> raw) {
    final Map<String, dynamic> json = Map<String, dynamic>.from(raw);
    return ChatAttachment(
      fileName: textOrFallback(
        json['file_name'] ?? json['attachment_name'] ?? json['nama_file'],
        'lampiran',
      ),
      url: textOrFallback(
        json['url'] ?? json['attachment_url'] ?? json['file_url'] ?? json['path'],
        '',
      ),
      mime: textOrFallback(
        json['mime'] ?? json['attachment_mime'] ?? json['mime_type'],
        '',
      ),
    );
  }
}

class ChatReplyPreview {
  const ChatReplyPreview({
    this.id = 0,
    this.senderName = '',
    this.message = '',
    this.attachmentName = '',
  });

  final int id;
  final String senderName;
  final String message;
  final String attachmentName;

  factory ChatReplyPreview.fromJson(Map<dynamic, dynamic> raw) {
    final Map<String, dynamic> json = Map<String, dynamic>.from(raw);
    final Map<String, dynamic> att = RoomChatService._mapOrEmpty(json['attachment'] ?? json['lampiran']);
    String attachmentName = textOrFallback(
      json['attachment_name'] ?? json['file_name'] ?? json['nama_file'],
      '',
    );
    if (attachmentName.isEmpty && att.isNotEmpty) {
      attachmentName = textOrFallback(
        att['file_name'] ?? att['attachment_name'] ?? att['nama_file'],
        '',
      );
    }
    return ChatReplyPreview(
      id: intOrNull(json['id'] ?? json['message_id'] ?? json['reply_to_id']) ?? 0,
      senderName: textOrFallback(
        json['sender_name'] ?? json['nama'] ?? json['employee_name'],
        '',
      ),
      message: textOrFallback(json['message'] ?? json['pesan'] ?? json['chat'], ''),
      attachmentName: attachmentName,
    );
  }

  String get previewText {
    if (message.trim().isNotEmpty) return message.trim();
    if (attachmentName.trim().isNotEmpty) return attachmentName.trim();
    return 'Pesan';
  }
}

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.message,
    this.senderName = '',
    this.senderRole = '',
    this.senderId,
    this.isMine = false,
    this.createdAt = '',
    this.createdAtIso = '',
    this.attachment,
    this.isReadByAll = false,
    this.readCount = 0,
    this.totalRecipients = 0,
    this.replyToId,
    this.replyPreview,
  });

  final int id;
  final String message;
  final String senderName;
  final String senderRole;
  final int? senderId;
  final bool isMine;
  final String createdAt;
  final String createdAtIso;
  final ChatAttachment? attachment;
  final bool isReadByAll;
  final int readCount;
  final int totalRecipients;
  final int? replyToId;
  final ChatReplyPreview? replyPreview;

  factory ChatMessage.fromJson(Map<dynamic, dynamic> raw) {
    final Map<String, dynamic> json = Map<String, dynamic>.from(raw);
    final Map<String, dynamic> attMap =
        RoomChatService._mapOrEmpty(json['attachment'] ?? json['lampiran']);
    ChatAttachment? attachment;
    if (attMap.isNotEmpty) {
      attachment = ChatAttachment.fromJson(attMap);
    } else if (textOrFallback(json['attachment_name'], '').isNotEmpty ||
        textOrFallback(json['attachment_url'], '').isNotEmpty) {
      attachment = ChatAttachment.fromJson(json);
    }
    final Map<String, dynamic> replyRaw = RoomChatService._mapOrEmpty(
      json['reply'] ??
          json['reply_preview'] ??
          json['reply_to'] ??
          json['quoted_message'],
    );
    final ChatReplyPreview? replyPreview =
        replyRaw.isNotEmpty ? ChatReplyPreview.fromJson(replyRaw) : null;
    final int readCount = intOrNull(
          json['read_count'] ?? json['dibaca_oleh'] ?? json['read_by_count'],
        ) ??
        0;
    final int totalRecipients = intOrNull(
          json['total_recipients'] ??
              json['total_penerima'] ??
              json['recipient_count'],
        ) ??
        0;
    final bool isReadByAll = json['is_read_by_all'] == true ||
        json['read_by_all'] == true ||
        json['semua_dibaca'] == true ||
        (totalRecipients > 0 && readCount >= totalRecipients);
    return ChatMessage(
      id: intOrNull(json['id'] ?? json['message_id']) ?? 0,
      message: textOrFallback(json['message'] ?? json['pesan'] ?? json['chat'], ''),
      senderName: textOrFallback(
        json['sender_name'] ?? json['nama'] ?? json['employee_name'],
        '',
      ),
      senderRole: textOrFallback(json['sender_role'] ?? json['role'], ''),
      senderId: intOrNull(
        json['sender_id'] ??
            json['sender_user_id'] ??
            json['user_id'] ??
            json['employee_id'],
      ),
      isMine: json['is_mine'] == true ||
          json['isMine'] == true ||
          json['is_mine']?.toString() == '1',
      createdAt: textOrFallback(json['created_at'], ''),
      createdAtIso: textOrFallback(
        json['created_at_iso'] ?? json['createdAtIso'] ?? json['created_at'],
        '',
      ),
      attachment: attachment,
      isReadByAll: isReadByAll,
      readCount: readCount,
      totalRecipients: totalRecipients,
      replyToId: intOrNull(json['reply_to_id'] ?? json['reply_id']),
      replyPreview: replyPreview,
    );
  }
}

class ChatMessageReader {
  const ChatMessageReader({
    required this.name,
    this.role = '',
    this.readAt = '',
  });

  final String name;
  final String role;
  final String readAt;

  factory ChatMessageReader.fromJson(Map<dynamic, dynamic> raw) {
    final Map<String, dynamic> json = Map<String, dynamic>.from(raw);
    return ChatMessageReader(
      name: textOrFallback(
        json['name'] ?? json['nama'] ?? json['employee_name'] ?? json['sender_name'],
        '-',
      ),
      role: textOrFallback(json['role'] ?? json['jabatan'] ?? json['sender_role'], ''),
      readAt: textOrFallback(
        json['read_at'] ?? json['readAt'] ?? json['dibaca_pada'] ?? json['created_at'],
        '',
      ),
    );
  }
}

class ChatMessageInfo {
  const ChatMessageInfo({
    required this.message,
    this.readers = const <ChatMessageReader>[],
    this.readCount = 0,
    this.totalRecipients = 0,
  });

  final ChatMessage message;
  final List<ChatMessageReader> readers;
  final int readCount;
  final int totalRecipients;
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
      final dynamic decoded = _decodeBody(response.body);
      final Map<String, dynamic> bodyMap =
          decoded is Map ? Map<String, dynamic>.from(decoded) : <String, dynamic>{};
      if (response.statusCode != 200) {
        throw RoomChatException(_pesanGagal(
          'Gagal memuat ruang obrolan',
          response,
          decoded: decoded,
        ));
      }
      if (bodyMap.isNotEmpty && _isStatusGagal(bodyMap)) {
        throw RoomChatException(_pesanGagal(
          'Gagal memuat ruang obrolan',
          response,
          decoded: bodyMap,
        ));
      }

      final dynamic payload = _payloadFromDecoded(decoded);
      final List<Map<String, dynamic>> roomsList = <Map<String, dynamic>>[];
      final Set<String> idsSudahAda = <String>{};
      void tambahRoom(dynamic room) {
        final Map<String, dynamic> map = _mapOrEmpty(room);
        if (map.isEmpty) return;
        final String id = textOrFallback(map['id'] ?? map['room_id'], '');
        if (id.isNotEmpty && !idsSudahAda.add(id)) return;
        roomsList.add(map);
      }

      void tambahDari(dynamic raw) {
        if (raw is List) {
          for (final dynamic item in raw) {
            tambahRoom(item);
          }
        } else if (raw is Map) {
          final Map<String, dynamic> map = Map<String, dynamic>.from(raw);
          final dynamic nested = map['data'] ??
              map['rooms'] ??
              map['conversations'] ??
              map['items'] ??
              map['result'];
          if (nested is List) {
            tambahDari(nested);
          } else {
            tambahRoom(map);
          }
        }
      }

      void ekstrak(dynamic source) {
        if (source is List) {
          tambahDari(source);
          return;
        }
        final Map<String, dynamic> map = _mapOrEmpty(source);
        if (map.isEmpty) return;
        tambahRoom(map['company_room']);
        tambahDari(map['rooms']);
        tambahDari(map['direct_rooms']);
        tambahDari(map['conversations']);
        tambahDari(map['group']);
        tambahDari(map['groups']);
        tambahDari(map['direct']);
        tambahDari(map['directs']);
        tambahDari(map['data']);
        tambahDari(map['items']);
        tambahDari(map['result']);
        // Jika tidak ada key daftar yang dikenali tapi map tampak seperti room.
        if (roomsList.isEmpty &&
            (map.containsKey('id') ||
                map.containsKey('room_id') ||
                map.containsKey('name') ||
                map.containsKey('room_name'))) {
          tambahRoom(map);
        }
      }

      ekstrak(payload);
      if (roomsList.isEmpty) ekstrak(decoded);
      return roomsList.map(ChatRoom.fromJson).toList();
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  static Future<List<ChatContact>> fetchContacts({http.Client? client}) async {
    final bool ownsClient = client == null;
    final http.Client httpClient = client ?? http.Client();
    try {
      // room_chat.php mengembalikan `peers` berisi user_id yang dipakai endpoint
      // open_direct. Ini sumber utama agar obrolan baru mendapat room_id numerik.
      final http.Response chatResponse = await httpClient
          .get(
            ApiConfig.uri(roomsEndpoint),
            headers: await _headers(),
          )
          .timeout(ApiConfig.requestTimeout);
      if (chatResponse.statusCode == 200) {
        final dynamic chatDecoded = _decodeBody(chatResponse.body);
        final dynamic chatPayload = _payloadFromDecoded(chatDecoded);
        final Map<String, dynamic> chatMap = _mapOrEmpty(chatPayload);
        final dynamic peers = chatMap['peers'] ?? chatMap['contacts'];
        if (peers is List && peers.isNotEmpty) {
          return peers
              .map(_mapOrEmpty)
              .where((Map<String, dynamic> m) => m.isNotEmpty)
              .map(ChatContact.fromJson)
              .toList();
        }
      }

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
      final dynamic decoded = _decodeBody(response.body);
      final Map<String, dynamic> bodyMap = _mapOrEmpty(decoded);
      if (response.statusCode != 200) {
        throw RoomChatException(
          _pesanGagal('Gagal memuat daftar karyawan', response, decoded: decoded),
        );
      }
      if (bodyMap.isNotEmpty && _isStatusGagal(bodyMap)) {
        throw RoomChatException(
          _pesanGagal('Gagal memuat daftar karyawan', response, decoded: bodyMap),
        );
      }
      return _listOf(_payloadFromDecoded(decoded))
          .map(ChatContact.fromJson)
          .toList();
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  static Future<ChatRoom> createGroup(
    String name,
    List<int> memberUserIds, {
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
              'action': 'create_group',
              'name': name.trim(),
              'member_user_ids': memberUserIds,
            }),
          )
          .timeout(ApiConfig.requestTimeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw RoomChatException(_pesanGagal('Gagal membuat grup', response));
      }
      dynamic payload = _payload(response.body);
      if (payload is Map<String, dynamic> && payload['data'] != null) {
        payload = payload['data'];
      }
      if (payload is! Map<String, dynamic>) {
        throw const RoomChatException('Grup tidak dapat dibuat.');
      }
      return ChatRoom.fromJson(payload);
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  static Future<ChatRoom> openDirectRoom(
    int userId, {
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
              'action': 'open_direct',
              'target_user_id': userId,
            }),
          )
          .timeout(ApiConfig.requestTimeout);
      if (response.statusCode != 200) {
        throw RoomChatException(_pesanGagal(
          'Gagal membuka obrolan',
          response,
        ));
      }
      dynamic payload = _payload(response.body);
      if (payload is Map<String, dynamic> && payload['data'] != null) {
        payload = payload['data'];
      }
      if (payload is! Map<String, dynamic>) {
        throw const RoomChatException('Room obrolan tidak ditemukan.');
      }
      return ChatRoom.fromJson(payload);
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  static Future<String> resolusiRoomId(
    String roomId, {
    http.Client? client,
  }) async {
    final String id = roomId.trim();
    if (int.tryParse(id) != null) return id;

    final bool ownsClient = client == null;
    final http.Client httpClient = client ?? http.Client();
    try {
      if (id == groupRoomId) {
        final http.Response response = await httpClient
            .get(
              ApiConfig.uri(roomsEndpoint),
              headers: await _headers(),
            )
            .timeout(ApiConfig.requestTimeout);
        if (response.statusCode == 200) {
          final dynamic payload = _payload(response.body);
          if (payload is Map<String, dynamic>) {
            final dynamic companyRoom = payload['company_room'];
            if (companyRoom is Map<String, dynamic>) {
              final String numericId =
                  textOrFallback(companyRoom['id'] ?? companyRoom['room_id'], '');
              final int? parsedId = int.tryParse(numericId);
              if (parsedId != null && parsedId > 0) {
                return numericId;
              }
            }
          }
        }
        return id;
      }

      if (id.startsWith('employee:')) {
        final int? userId = int.tryParse(id.substring('employee:'.length).trim());
        if (userId != null && userId > 0) {
          final ChatRoom room = await openDirectRoom(
            userId,
            client: httpClient,
          );
          if (int.tryParse(room.id) != null) return room.id;
        }
      }
      return id;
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
      final String roomIdNumerik = await resolusiRoomId(
        roomId,
        client: httpClient,
      );
      final Uri uri = ApiConfig.uri(messagesEndpoint).replace(
        queryParameters: <String, String>{'room_id': roomIdNumerik},
      );
      final http.Response response = await httpClient
          .get(uri, headers: await _headers())
          .timeout(ApiConfig.requestTimeout);
      final dynamic decoded = _decodeBody(response.body);
      final Map<String, dynamic> bodyMap = _mapOrEmpty(decoded);
      if (response.statusCode != 200) {
        throw RoomChatException(
          _pesanGagal('Gagal memuat pesan', response, decoded: decoded),
        );
      }
      if (bodyMap.isNotEmpty && _isStatusGagal(bodyMap)) {
        throw RoomChatException(
          _pesanGagal('Gagal memuat pesan', response, decoded: bodyMap),
        );
      }

      dynamic payload = _payloadFromDecoded(decoded);
      if (payload is Map && (payload['data'] is List || payload['messages'] is List)) {
        final Map<String, dynamic> p = Map<String, dynamic>.from(payload);
        payload = p['data'] ?? p['messages'];
      }
      if (payload is! List) {
        final dynamic alt = bodyMap['messages'] ?? bodyMap['data'];
        if (alt is List) payload = alt;
      }
      if (payload is! List) return const <ChatMessage>[];

      return payload
          .map(_mapOrEmpty)
          .where((Map<String, dynamic> m) => m.isNotEmpty)
          .map(ChatMessage.fromJson)
          .toList();
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  static Future<ChatMessage> sendMessage(
    String roomId,
    String message, {
    int? replyToId,
    http.Client? client,
  }) async {
    final bool ownsClient = client == null;
    final http.Client httpClient = client ?? http.Client();
    try {
      final String roomIdNumerik = await resolusiRoomId(
        roomId,
        client: httpClient,
      );
      final http.Response response = await httpClient
          .post(
            ApiConfig.uri(sendEndpoint),
            headers: await _headers(),
            body: jsonEncode(<String, dynamic>{
              'action': 'send',
              'room_id': roomIdNumerik,
              'message': message.trim(),
              if (replyToId != null && replyToId > 0) 'reply_to_id': replyToId,
            }),
          )
          .timeout(ApiConfig.requestTimeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw RoomChatException(_pesanGagal('Gagal mengirim pesan', response));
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
    int? replyToId,
    http.Client? client,
  }) async {
    final String roomIdNumerik = await resolusiRoomId(
      roomId,
      client: client,
    );
    final http.Response response = await _sendMultipart(
      fields: <String, String>{
        'action': 'send',
        'room_id': roomIdNumerik,
        'message': message.trim(),
        if (replyToId != null && replyToId > 0)
          'reply_to_id': replyToId.toString(),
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

  static Future<void> deleteMessage(
    String roomId,
    int messageId, {
    http.Client? client,
  }) async {
    final bool ownsClient = client == null;
    final http.Client httpClient = client ?? http.Client();
    try {
      final String roomIdNumerik = await resolusiRoomId(roomId, client: httpClient);
      final http.Response response = await httpClient
          .post(
            ApiConfig.uri(sendEndpoint),
            headers: await _headers(),
            body: jsonEncode(<String, dynamic>{
              'action': 'delete_message',
              'room_id': roomIdNumerik,
              'message_id': messageId,
            }),
          )
          .timeout(ApiConfig.requestTimeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw RoomChatException(_pesanGagal('Gagal menghapus pesan', response));
      }
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  static Future<ChatMessageInfo> fetchMessageInfo(
    String roomId,
    int messageId, {
    http.Client? client,
  }) async {
    final bool ownsClient = client == null;
    final http.Client httpClient = client ?? http.Client();
    try {
      final String roomIdNumerik = await resolusiRoomId(roomId, client: httpClient);
      final http.Response response = await httpClient
          .post(
            ApiConfig.uri(sendEndpoint),
            headers: await _headers(),
            body: jsonEncode(<String, dynamic>{
              'action': 'message_info',
              'room_id': roomIdNumerik,
              'message_id': messageId,
            }),
          )
          .timeout(ApiConfig.requestTimeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw RoomChatException(_pesanGagal('Gagal memuat info pesan', response));
      }
      dynamic payload = _payload(response.body);
      if (payload is Map<String, dynamic> && payload['data'] is Map<String, dynamic>) {
        payload = payload['data'];
      }
      final Map<String, dynamic> map =
          payload is Map<String, dynamic> ? payload : <String, dynamic>{};
      final dynamic msgRaw = map['message'] ?? map['pesan'] ?? map;
      final ChatMessage message = msgRaw is Map<String, dynamic>
          ? ChatMessage.fromJson(msgRaw)
          : ChatMessage.fromJson(map);
      final dynamic readersRaw =
          map['readers'] ?? map['pembaca'] ?? map['reads'] ?? map['detail_pembaca'];
      final List<ChatMessageReader> readers = readersRaw is List
          ? readersRaw
              .whereType<Map<String, dynamic>>()
              .map(ChatMessageReader.fromJson)
              .toList()
          : const <ChatMessageReader>[];
      final int readCount = intOrNull(
            map['read_count'] ?? map['dibaca_oleh'] ?? message.readCount,
          ) ??
          readers.length;
      final int totalRecipients = intOrNull(
            map['total_recipients'] ?? map['total_penerima'] ?? message.totalRecipients,
          ) ??
          0;
      return ChatMessageInfo(
        message: message,
        readers: readers,
        readCount: readCount,
        totalRecipients: totalRecipients,
      );
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  static Future<void> forwardMessage(
    String sourceRoomId,
    int messageId,
    List<String> targetRoomIds, {
    http.Client? client,
  }) async {
    final bool ownsClient = client == null;
    final http.Client httpClient = client ?? http.Client();
    try {
      final String roomIdNumerik =
          await resolusiRoomId(sourceRoomId, client: httpClient);
      final List<String> resolvedTargets = <String>[];
      for (final String target in targetRoomIds) {
        resolvedTargets.add(await resolusiRoomId(target, client: httpClient));
      }
      final http.Response response = await httpClient
          .post(
            ApiConfig.uri(sendEndpoint),
            headers: await _headers(),
            body: jsonEncode(<String, dynamic>{
              'action': 'forward_message',
              'room_id': roomIdNumerik,
              'message_id': messageId,
              'target_room_ids': resolvedTargets,
            }),
          )
          .timeout(ApiConfig.requestTimeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw RoomChatException(_pesanGagal('Gagal meneruskan pesan', response));
      }
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  static Future<http.Response> _sendMultipart({
    required Map<String, String> fields,
    required List<HrTicketUpload> attachments,
    http.Client? client,
  }) async {
    final bool ownsClient = client == null;
    final http.Client httpClient = client ?? http.Client();
    try {
      final String? token = await AppSession.resolveToken();
      final http.MultipartRequest request = http.MultipartRequest(
        'POST',
        ApiConfig.uri(sendEndpoint),
      )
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
          fieldNames: const <String>['attachments[]'],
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
          _mapOrEmpty(decoded);
      final dynamic statusRaw = d['status'];
      final bool statusOk = statusRaw == true ||
          statusRaw == 1 ||
          statusRaw?.toString().toLowerCase() == 'true' ||
          statusRaw?.toString().toLowerCase() == 'success' ||
          statusRaw?.toString().toLowerCase() == 'ok';
      final bool ok = (response.statusCode >= 200 && response.statusCode < 300) &&
          (statusRaw == null || statusOk);
      if (!ok) {
        throw RoomChatException(
          _pesanGagal('Gagal mengirim lampiran chat', response, decoded: decoded),
        );
      }
      return response;
    } finally {
      if (ownsClient) httpClient.close();
    }
  }



  static Future<Map<String, String>> _headers() async =>
      ApiConfig.authHeaders(await AppSession.resolveToken());

  static String _pesanGagal(
    String prefix,
    http.Response response, {
    dynamic decoded,
  }) {
    final dynamic body = decoded ?? _decodeBody(response.body);
    final String serverMessage = _serverMessage(body);
    if (serverMessage.isNotEmpty) {
      return '$prefix (HTTP ${response.statusCode}): $serverMessage';
    }
    final String raw = response.body.trim();
    if (raw.isNotEmpty && raw.length <= 200) {
      return '$prefix (HTTP ${response.statusCode}): $raw';
    }
    return '$prefix (HTTP ${response.statusCode})';
  }

  static dynamic _decodeBody(String body) {
    if (body.trim().isEmpty) return null;
    try {
      return jsonDecode(body);
    } on FormatException {
      return null;
    }
  }

  static Map<String, dynamic> _mapOrEmpty(dynamic raw) {
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) return Map<String, dynamic>.from(raw);
    return <String, dynamic>{};
  }

  static bool _isStatusGagal(Map<String, dynamic> body) {
    final dynamic status = body['status'] ?? body['success'] ?? body['ok'];
    if (status is bool) return !status;
    if (status is num) return status == 0;
    final String text = status?.toString().trim().toLowerCase() ?? '';
    return text == 'false' || text == 'error' || text == 'fail' || text == 'failed';
  }

  static String _serverMessage(dynamic body) {
    final Map<String, dynamic> map = _mapOrEmpty(body);
    if (map.isEmpty) return '';
    final dynamic msg = map['message'] ??
        map['error'] ??
        map['msg'] ??
        map['pesan'] ??
        map['detail'];
    if (msg is String) return msg.trim();
    if (msg != null) {
      final String text = msg.toString().trim();
      if (text.isNotEmpty && text.toLowerCase() != 'null') return text;
    }
    return '';
  }

  static dynamic _payloadFromDecoded(dynamic decoded) {
    if (decoded is List) return decoded;
    final Map<String, dynamic> map = _mapOrEmpty(decoded);
    if (map.isEmpty) return decoded;
    return map['data'] ??
        map['rooms'] ??
        map['conversations'] ??
        map['contacts'] ??
        map['employees'] ??
        map['messages'] ??
        map['result'] ??
        map['items'] ??
        map;
  }

  static dynamic _payload(String body) => _payloadFromDecoded(_decodeBody(body));

  static List<Map<String, dynamic>> _listOf(dynamic raw) {
    if (raw is List) {
      return raw
          .map(_mapOrEmpty)
          .where((Map<String, dynamic> m) => m.isNotEmpty)
          .toList();
    }
    final Map<String, dynamic> map = _mapOrEmpty(raw);
    if (map.isEmpty) return const <Map<String, dynamic>>[];
    for (final String key in const <String>[
      'data',
      'rooms',
      'conversations',
      'contacts',
      'employees',
      'messages',
      'peers',
      'items',
      'result',
    ]) {
      final dynamic value = map[key];
      if (value is List) {
        return value
            .map(_mapOrEmpty)
            .where((Map<String, dynamic> m) => m.isNotEmpty)
            .toList();
      }
    }
    return const <Map<String, dynamic>>[];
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

  static Future<void> deleteConversation(
    String roomId, {
    http.Client? client,
  }) async {
    final bool ownsClient = client == null;
    final http.Client httpClient = client ?? http.Client();
    try {
      final String roomIdNumerik = await resolusiRoomId(roomId, client: httpClient);
      final http.Response response = await httpClient
          .post(
            ApiConfig.uri(sendEndpoint),
            headers: await _headers(),
            body: jsonEncode(<String, dynamic>{
              'action': 'delete_conversation',
              'room_id': roomIdNumerik,
            }),
          )
          .timeout(ApiConfig.requestTimeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw RoomChatException(
          _pesanGagal('Gagal menghapus obrolan', response),
        );
      }
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  static Future<Map<String, dynamic>> fetchGroupInfo(
    String roomId, {
    http.Client? client,
  }) async {
    final bool ownsClient = client == null;
    final http.Client httpClient = client ?? http.Client();
    try {
      final String roomIdNumerik = await resolusiRoomId(roomId, client: httpClient);
      final http.Response response = await httpClient
          .post(
            ApiConfig.uri(sendEndpoint),
            headers: await _headers(),
            body: jsonEncode(<String, dynamic>{
              'action': 'group_info',
              'room_id': roomIdNumerik,
            }),
          )
          .timeout(ApiConfig.requestTimeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw RoomChatException(_pesanGagal('Gagal memuat info grup', response));
      }
      final dynamic payload = _payload(response.body);
      if (payload is Map<String, dynamic>) {
        final dynamic data = payload['data'];
        if (data is Map<String, dynamic>) return data;
        return payload;
      }
      return <String, dynamic>{};
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  static Future<List<ChatContact>> fetchGroupMembers(
    String roomId, {
    http.Client? client,
  }) async {
    final bool ownsClient = client == null;
    final http.Client httpClient = client ?? http.Client();
    try {
      final String roomIdNumerik = await resolusiRoomId(roomId, client: httpClient);
      final http.Response response = await httpClient
          .post(
            ApiConfig.uri(sendEndpoint),
            headers: await _headers(),
            body: jsonEncode(<String, dynamic>{
              'action': 'group_members',
              'room_id': roomIdNumerik,
            }),
          )
          .timeout(ApiConfig.requestTimeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw RoomChatException(_pesanGagal('Gagal memuat anggota grup', response));
      }
      final dynamic payload = _payload(response.body);
      dynamic list = payload;
      if (payload is Map<String, dynamic>) {
        list = payload['members'] ?? payload['users'] ?? payload['data'] ?? payload;
        if (list is Map<String, dynamic>) {
          list = list['members'] ?? list['users'] ?? list['data'];
        }
      }
      if (list is! List) return const <ChatContact>[];
      return list.whereType<Map<String, dynamic>>().map(ChatContact.fromJson).toList();
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  static Future<void> addGroupMembers(
    String roomId,
    List<int> memberUserIds, {
    http.Client? client,
  }) async {
    final bool ownsClient = client == null;
    final http.Client httpClient = client ?? http.Client();
    try {
      final String roomIdNumerik = await resolusiRoomId(roomId, client: httpClient);
      final http.Response response = await httpClient
          .post(
            ApiConfig.uri(sendEndpoint),
            headers: await _headers(),
            body: jsonEncode(<String, dynamic>{
              'action': 'add_group_members',
              'room_id': roomIdNumerik,
              'member_user_ids': memberUserIds,
            }),
          )
          .timeout(ApiConfig.requestTimeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw RoomChatException(_pesanGagal('Gagal menambah anggota', response));
      }
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  static Future<void> removeGroupMember(
    String roomId,
    int memberUserId, {
    http.Client? client,
  }) async {
    final bool ownsClient = client == null;
    final http.Client httpClient = client ?? http.Client();
    try {
      final String roomIdNumerik = await resolusiRoomId(roomId, client: httpClient);
      final http.Response response = await httpClient
          .post(
            ApiConfig.uri(sendEndpoint),
            headers: await _headers(),
            body: jsonEncode(<String, dynamic>{
              'action': 'remove_group_member',
              'room_id': roomIdNumerik,
              'member_user_id': memberUserId,
              'user_id': memberUserId,
            }),
          )
          .timeout(ApiConfig.requestTimeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw RoomChatException(_pesanGagal('Gagal mengeluarkan anggota', response));
      }
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  static Future<void> updateGroupInfo(
    String roomId, {
    String? name,
    String? description,
    String? avatarBase64,
    http.Client? client,
  }) async {
    final bool ownsClient = client == null;
    final http.Client httpClient = client ?? http.Client();
    try {
      final String roomIdNumerik = await resolusiRoomId(roomId, client: httpClient);
      final Map<String, dynamic> body = <String, dynamic>{
        'action': 'update_group_info',
        'room_id': roomIdNumerik,
      };
      if (name != null) body['name'] = name.trim();
      if (description != null) body['description'] = description.trim();
      if (avatarBase64 != null && avatarBase64.trim().isNotEmpty) {
        body['avatar_base64'] = avatarBase64.trim();
      }
      final http.Response response = await httpClient
          .post(
            ApiConfig.uri(sendEndpoint),
            headers: await _headers(),
            body: jsonEncode(body),
          )
          .timeout(ApiConfig.requestTimeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw RoomChatException(_pesanGagal('Gagal memperbarui info grup', response));
      }
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  static Future<void> leaveGroup(
    String roomId, {
    http.Client? client,
  }) async {
    final bool ownsClient = client == null;
    final http.Client httpClient = client ?? http.Client();
    try {
      final String roomIdNumerik = await resolusiRoomId(roomId, client: httpClient);
      final http.Response response = await httpClient
          .post(
            ApiConfig.uri(sendEndpoint),
            headers: await _headers(),
            body: jsonEncode(<String, dynamic>{
              'action': 'leave_group',
              'room_id': roomIdNumerik,
            }),
          )
          .timeout(ApiConfig.requestTimeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw RoomChatException(_pesanGagal('Gagal keluar dari grup', response));
      }
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  static Future<String> exportChat(
    String roomId, {
    http.Client? client,
  }) async {
    final bool ownsClient = client == null;
    final http.Client httpClient = client ?? http.Client();
    try {
      final String roomIdNumerik = await resolusiRoomId(roomId, client: httpClient);
      final http.Response response = await httpClient
          .post(
            ApiConfig.uri(sendEndpoint),
            headers: await _headers(),
            body: jsonEncode(<String, dynamic>{
              'action': 'export_chat',
              'room_id': roomIdNumerik,
            }),
          )
          .timeout(ApiConfig.requestTimeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw RoomChatException(_pesanGagal('Gagal mengekspor chat', response));
      }
      final String body = response.body.trim();
      try {
        final dynamic decoded = jsonDecode(body);
        if (decoded is Map<String, dynamic>) {
          final dynamic data = decoded['data'] ?? decoded;
          if (data is String) return data;
          if (data is Map<String, dynamic>) {
            final dynamic text = data['text'] ?? data['content'] ?? data['export'] ?? data['chat'];
            if (text is String) return text;
          }
        }
      } catch (_) {}
      return body;
    } finally {
      if (ownsClient) httpClient.close();
    }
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
