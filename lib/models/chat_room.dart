class ChatRoom {
  const ChatRoom({
    required this.id,
    required this.name,
    this.peerName = '',
    this.peerRole = '',
    this.peerEmployeeId,
    this.lastMessage = '',
    this.isGroup = false,
    this.description = '',
    this.memberCount,
    this.isCreator = false,
    this.avatarUrl = '',
    this.creatorId,
  });

  final String id;
  final String name;
  final String peerName;
  final String peerRole;
  final int? peerEmployeeId;
  final String lastMessage;
  final bool isGroup;
  final String description;
  final int? memberCount;
  final bool isCreator;
  final String avatarUrl;
  final int? creatorId;

  factory ChatRoom.fromJson(Map<dynamic, dynamic> raw) {
    final Map<String, dynamic> json = Map<String, dynamic>.from(raw);
    final String id = textOrFallback(json['room_id'] ?? json['id'], '');
    final String roomType =
        textOrFallback(json['room_type'] ?? json['tipe'], '').toLowerCase();
    final bool group = json['is_group'] == true ||
        json['is_group']?.toString() == '1' ||
        roomType == 'group' ||
        roomType == 'company_general' ||
        id == 'company';
    final dynamic mc = json['member_count'] ??
        json['jumlah_anggota'] ??
        json['members_count'] ??
        json['total_members'];
    final int? memberCount = intOrNull(mc);
    final bool isCreator = json['is_creator'] == true ||
        json['is_creator']?.toString() == '1' ||
        json['isCreator'] == true ||
        json['creator'] == true ||
        json['is_owner'] == true;
    return ChatRoom(
      id: id,
      name:
          textOrFallback(json['room_name'] ?? json['name'] ?? json['nama'], ''),
      peerName: textOrFallback(
        json['peer_name'] ?? json['nama_lawan_bicara'] ?? json['name'],
        '',
      ),
      peerRole: textOrFallback(json['peer_role'] ?? json['role'], ''),
      peerEmployeeId: intOrNull(
        json['peer_employee_id'] ?? json['employee_id'],
      ),
      lastMessage:
          textOrFallback(json['last_message'] ?? json['pesan_terakhir'], ''),
      isGroup: group,
      description: textOrFallback(
        json['description'] ?? json['deskripsi'] ?? json['group_description'],
        '',
      ),
      memberCount: memberCount,
      isCreator: isCreator,
      avatarUrl: textOrFallback(
        json['avatar_url'] ??
            json['avatar'] ??
            json['photo'] ??
            json['foto_grup'] ??
            json['group_photo'],
        '',
      ),
      creatorId: intOrNull(
        json['creator_id'] ?? json['created_by'] ?? json['owner_id'],
      ),
    );
  }

  ChatRoom copyWith({
    String? id,
    String? name,
    String? peerName,
    String? peerRole,
    int? peerEmployeeId,
    String? lastMessage,
    bool? isGroup,
    String? description,
    int? memberCount,
    bool? isCreator,
    String? avatarUrl,
    int? creatorId,
  }) {
    return ChatRoom(
      id: id ?? this.id,
      name: name ?? this.name,
      peerName: peerName ?? this.peerName,
      peerRole: peerRole ?? this.peerRole,
      peerEmployeeId: peerEmployeeId ?? this.peerEmployeeId,
      lastMessage: lastMessage ?? this.lastMessage,
      isGroup: isGroup ?? this.isGroup,
      description: description ?? this.description,
      memberCount: memberCount ?? this.memberCount,
      isCreator: isCreator ?? this.isCreator,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      creatorId: creatorId ?? this.creatorId,
    );
  }
}

String textOrFallback(dynamic value, String fallback) {
  if (value == null) return fallback;
  final String text = value.toString().trim();
  if (text.isEmpty || text.toLowerCase() == 'null') return fallback;
  return text;
}

int? intOrNull(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value.trim());
  return null;
}
