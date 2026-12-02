import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

import '../models/chat_conversation.dart';
import '../models/chat_room.dart';
import '../services/room_chat_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_refresh_indicator.dart';
import '../widgets/app_toast.dart';
import '../widgets/glass_app_bar.dart';
import 'chat_detail_screen.dart';

typedef ChatRoomLoader = Future<List<ChatRoom>> Function();
typedef ChatContactLoader = Future<List<ChatContact>> Function();

class RoomChatScreen extends StatefulWidget {
  const RoomChatScreen({
    super.key,
    this.httpClient,
    this.roomLoader,
    this.contactLoader,
  });

  final http.Client? httpClient;
  final ChatRoomLoader? roomLoader;
  final ChatContactLoader? contactLoader;

  @override
  State<RoomChatScreen> createState() => _RoomChatScreenState();
}

class _RoomChatScreenState extends State<RoomChatScreen> {
  static const ChatRoom _groupRoom = ChatRoom(
    id: RoomChatService.groupRoomId,
    name: 'Ruang Obrolan Karyawan',
    isGroup: true,
  );

  List<ChatRoom> _rooms = const <ChatRoom>[_groupRoom];
  List<ChatConversation> _conversations = const <ChatConversation>[];
  bool _isLoading = true;
  String? _error;
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void initState() {
    super.initState();
    _loadRecent();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadRecent() async {
    try {
      final conversations = await RoomChatService.getConversations();
      if (!mounted) return;
      setState(() => _conversations = conversations);
    } catch (_) {}
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final List<ChatRoom> rooms = widget.roomLoader != null
          ? await widget.roomLoader!()
          : await RoomChatService.fetchRooms(client: widget.httpClient);
      if (!mounted) return;
      final bool hasGroup = rooms.any(
        (ChatRoom room) => room.isGroup || room.id == _groupRoom.id,
      );
      setState(() {
        _rooms = <ChatRoom>[
          if (!hasGroup) _groupRoom,
          ...rooms.where(
            (ChatRoom room) => room.isGroup || room.id == _groupRoom.id,
          ),
        ];
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      // Jika API gagal tapi masih ada riwayat cache, tampilkan cache tanpa error.
      if (_conversations.isNotEmpty) {
        setState(() => _isLoading = false);
        return;
      }
      setState(() {
        _error = _formatErrorMessage(error);
        _isLoading = false;
      });
    }
  }

  Future<void> _bukaRoom(ChatRoom room) async {
    await RoomChatService.markAsRead(room.id);
    if (!mounted) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ChatDetailScreen(
          room: room,
          httpClient: widget.httpClient,
        ),
      ),
    );
    if (!mounted) return;
    await _loadRecent();
    await _load();
  }

  Future<void> _pilihRekan() async {
    try {
      final List<ChatContact> contacts = widget.contactLoader != null
          ? await widget.contactLoader!()
          : await RoomChatService.fetchContacts(client: widget.httpClient);
      if (!mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: AppColors.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        builder: (BuildContext context) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Text(
                  'Mulai Obrolan Baru',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Pilih rekan kerja yang ingin dihubungi.',
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 16),
                if (contacts.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Text(
                      'Tidak ada rekan kerja yang tersedia.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  )
                else
                  Flexible(
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: contacts.length,
                      itemBuilder: (BuildContext context, int index) {
                        final ChatContact contact = contacts[index];
                        return _ContactListTile(
                          contact: contact,
                          onTap: () async {
                            Navigator.of(context).pop();
                            ChatRoom room = contact.toRoom();
                            if (widget.contactLoader == null) {
                              try {
                                room = await RoomChatService.openDirectRoom(
                                  contact.userId,
                                  client: widget.httpClient,
                                );
                              } catch (_) {}
                            }
                            await _bukaRoom(room);
                          },
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      AppToast.error('Gagal memuat daftar karyawan.');
    }
  }

  List<ChatConversation> get _filteredConversations {
    if (_query.isEmpty) return _conversations;
    final String q = _query.toLowerCase();
    return _conversations.where((ChatConversation c) {
      return c.displayName.toLowerCase().contains(q) ||
          c.displayRole.toLowerCase().contains(q) ||
          c.displayLastMessage.toLowerCase().contains(q);
    }).toList();
  }

  List<ChatRoom> get _groupRooms {
    return _rooms.where((ChatRoom r) => r.isGroup).toList();
  }

  String _formatErrorMessage(dynamic error) {
    final String message = error.toString();
    if (message.startsWith('Gagal memuat ruang obrolan')) {
      return message;
    }
    if (message.contains('HTTP')) {
      return message;
    }
    if (message.contains('SocketException') ||
        message.contains('Connection failed') ||
        message.contains('timeout')) {
      return 'Tidak dapat terhubung ke server. Periksa koneksi internet.';
    }
    return message.isNotEmpty ? message : 'Gagal memuat ruang obrolan';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: const GlassAppBar(
        title: Text('Obrolan'),
        showBackButton: false,
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: <Widget>[
            _buildSearchBar(),
            Expanded(
              child: AppRefreshIndicator(
                onRefresh: () async {
                  await _loadRecent();
                  await _load();
                },
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : _error != null
                        ? _buildErrorState()
                        : _buildConversationList(),
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _pilihRekan,
        icon: const Icon(Icons.person_add_alt_1_rounded, size: 20),
        label: const Text('Obrolan Baru'),
      ),
    );
  }

  Widget _buildSearchBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
      child: TextField(
        controller: _searchController,
        onChanged: (String value) {
          setState(() => _query = value);
        },
        decoration: InputDecoration(
          hintText: 'Cari obrolan...',
          hintStyle: const TextStyle(
            fontSize: 14,
            color: AppColors.textSecondary,
          ),
          prefixIcon: const Icon(
            Icons.search_rounded,
            size: 20,
            color: AppColors.textSecondary,
          ),
          suffixIcon: _query.isNotEmpty
              ? IconButton(
                  icon: const Icon(
                    Icons.clear_rounded,
                    size: 20,
                    color: AppColors.textSecondary,
                  ),
                  onPressed: () {
                    _searchController.clear();
                    setState(() => _query = '');
                  },
                )
              : null,
          filled: true,
          fillColor: AppColors.field,
          contentPadding: const EdgeInsets.symmetric(vertical: 14),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: AppColors.primary, width: 1.4),
          ),
        ),
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Icon(
            Icons.error_outline_rounded,
            size: 48,
            color: AppColors.textSecondary,
          ),
          const SizedBox(height: 12),
          Text(
            _error!,
            style: const TextStyle(
              fontSize: 14,
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w600,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          FilledButton.tonalIcon(
            onPressed: () {
              setState(() => _error = null);
              _load();
            },
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Coba Lagi'),
          ),
        ],
      ),
    );
  }

  Widget _buildConversationList() {
    final List<ChatConversation> conversations = _filteredConversations;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 100),
      children: <Widget>[
        if (_groupRooms.isNotEmpty) ...<Widget>[
          _buildSectionHeader('Ruang Grup'),
          const SizedBox(height: 10),
          for (final ChatRoom room in _groupRooms)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _ConversationCard(
                room: room,
                conversation: null,
                onTap: () => _bukaRoom(room),
              ),
            ),
        ],
        const SizedBox(height: 16),
        _buildSectionHeader('Obrolan Pribadi'),
        const SizedBox(height: 10),
        if (conversations.isEmpty) ...<Widget>[
          _buildEmptyState(),
        ] else
          for (final ChatConversation conversation in conversations)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _ConversationCard(
                room: conversation.room,
                conversation: conversation,
                onTap: () => _bukaRoom(conversation.room),
              ),
            ),
        const SizedBox(height: 20),
      ],
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w800,
          color: AppColors.textSecondary,
          letterSpacing: 0.4,
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 60),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(24),
            ),
            child: const Icon(
              Icons.chat_bubble_outline_rounded,
              size: 40,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Belum ada riwayat obrolan',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Mulai obrolan dengan rekan kerja Anda.',
            style: TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _ContactListTile extends StatelessWidget {
  const _ContactListTile({
    required this.contact,
    required this.onTap,
  });

  final ChatContact contact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final String nama = contact.name.isEmpty ? contact.username : contact.name;
    final String inisial = nama.isNotEmpty ? nama[0].toUpperCase() : '?';
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: AppColors.primary.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Center(
          child: Text(
            inisial,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppColors.primary,
            ),
          ),
        ),
      ),
      title: Text(
        nama,
        style: const TextStyle(
          fontSize: 14.5,
          fontWeight: FontWeight.w800,
          color: AppColors.textPrimary,
        ),
      ),
      subtitle: <String>[
        if (contact.role.isNotEmpty) contact.role,
        if (contact.department.isNotEmpty) contact.department,
      ].join(' • ').isNotEmpty
          ? Text(
              <String>[
                if (contact.role.isNotEmpty) contact.role,
                if (contact.department.isNotEmpty) contact.department,
              ].join(' • '),
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            )
          : null,
      trailing: const Icon(
        Icons.chat_rounded,
        size: 20,
        color: AppColors.primary,
      ),
      onTap: onTap,
    );
  }
}

class _ConversationCard extends StatelessWidget {
  const _ConversationCard({
    required this.room,
    this.conversation,
    required this.onTap,
  });

  final ChatRoom room;
  final ChatConversation? conversation;
  final VoidCallback onTap;

  String get _displayName {
    if (room.isGroup) return room.name;
    return room.peerName.isNotEmpty ? room.peerName : room.name;
  }

  String get _initials {
    final String nama = _displayName.trim();
    if (nama.isEmpty) return '?';
    return nama
        .split(RegExp(r'\s+'))
        .where((String part) => part.isNotEmpty)
        .take(2)
        .map((String part) => part[0].toUpperCase())
        .join();
  }

  String get _lastMessage {
    if (room.lastMessage.isNotEmpty) return room.lastMessage;
    return room.isGroup ? 'Grup karyawan & HR' : 'Mulai percakapan';
  }

  String? get _timeLabel {
    if (conversation?.lastMessageAt == null) return null;
    return DateFormat('HH:mm', 'id_ID').format(conversation!.lastMessageAt!);
  }

  @override
  Widget build(BuildContext context) {
    final bool isGroup = room.isGroup;
    final int unread = conversation?.unreadCount ?? 0;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppColors.textPrimary.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Row(
            children: <Widget>[
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  gradient: isGroup ? AppColors.primaryGradient : null,
                  color: isGroup ? null : AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Center(
                  child: isGroup
                      ? const Icon(
                          Icons.groups_rounded,
                          color: Colors.white,
                          size: 24,
                        )
                      : Text(
                          _initials,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: AppColors.primary,
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            _displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        if (_timeLabel != null) ...<Widget>[
                          const SizedBox(width: 8),
                          Text(
                            _timeLabel!,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: unread > 0
                                  ? AppColors.primary
                                  : AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (!isGroup && room.peerRole.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.field,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          room.peerRole.toUpperCase(),
                          style: const TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 6),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            _lastMessage,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: unread > 0
                                  ? FontWeight.w800
                                  : FontWeight.w500,
                              color: unread > 0
                                  ? AppColors.textPrimary
                                  : AppColors.textSecondary,
                            ),
                          ),
                        ),
                        if (unread > 0) ...<Widget>[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              unread.toString(),
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: AppColors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
