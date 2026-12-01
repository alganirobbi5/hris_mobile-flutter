import 'package:intl/intl.dart';

import 'chat_room.dart';

class ChatConversation {
  const ChatConversation({
    required this.room,
    required this.lastMessageAt,
    required this.unreadCount,
  });

  final ChatRoom room;
  final DateTime? lastMessageAt;
  final int unreadCount;

  String get displayName {
    if (room.isGroup) return room.name;
    return room.peerName.isNotEmpty ? room.peerName : room.name;
  }

  String get displayRole => room.peerRole;

  String get displayLastMessage {
    if (room.lastMessage.isNotEmpty) return room.lastMessage;
    return room.isGroup ? 'Grup karyawan & HR' : 'Mulai percakapan';
  }

  String get timeLabel {
    if (lastMessageAt == null) return '';
    return DateFormat('HH:mm', 'id_ID').format(lastMessageAt!);
  }

  String get initials {
    final String nama = displayName.trim();
    if (nama.isEmpty) return '?';
    return nama
        .split(RegExp(r'\s+'))
        .where((String part) => part.isNotEmpty)
        .take(2)
        .map((String part) => part[0].toUpperCase())
        .join();
  }

  bool get isGroup => room.isGroup;

  String get roomId => room.id;

  int? get peerEmployeeId => room.peerEmployeeId;

  factory ChatConversation.fromRoom(
    ChatRoom room, {
    required DateTime? lastMessageAt,
    required int unreadCount,
  }) {
    return ChatConversation(
      room: room,
      lastMessageAt: lastMessageAt,
      unreadCount: unreadCount,
    );
  }

  ChatConversation copyWith({
    ChatRoom? room,
    DateTime? lastMessageAt,
    int? unreadCount,
  }) {
    return ChatConversation(
      room: room ?? this.room,
      lastMessageAt: lastMessageAt ?? this.lastMessageAt,
      unreadCount: unreadCount ?? this.unreadCount,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': room.id,
      'name': room.name,
      'peerName': room.peerName,
      'peerRole': room.peerRole,
      'peerEmployeeId': room.peerEmployeeId,
      'lastMessage': room.lastMessage,
      'isGroup': room.isGroup,
      'lastMessageAt': lastMessageAt?.toIso8601String(),
      'unreadCount': unreadCount,
    };
  }

  factory ChatConversation.fromJson(Map<String, dynamic> json) {
    final ChatRoom room = ChatRoom(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      peerName: (json['peerName'] ?? '').toString(),
      peerRole: (json['peerRole'] ?? '').toString(),
      peerEmployeeId: int.tryParse((json['peerEmployeeId'] ?? '').toString()),
      lastMessage: (json['lastMessage'] ?? '').toString(),
      isGroup: (json['isGroup'] ?? false) == true,
    );
    final DateTime? lastMessageAt;
    final dynamic rawLastMessageAt = json['lastMessageAt'];
    if (rawLastMessageAt != null) {
      lastMessageAt = DateTime.tryParse(rawLastMessageAt.toString());
    } else {
      lastMessageAt = null;
    }
    return ChatConversation(
      room: room,
      lastMessageAt: lastMessageAt,
      unreadCount: int.tryParse(json['unreadCount']?.toString() ?? '0') ?? 0,
    );
  }
}
