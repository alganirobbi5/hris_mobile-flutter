import 'dart:async';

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

const bool kEnableRoomChatDev =
    bool.fromEnvironment('DEV_MODE', defaultValue: false) ||
        bool.fromEnvironment('ENABLE_ROOM_CHAT', defaultValue: false);

class RoomChatScreen extends StatefulWidget {
  const RoomChatScreen({
    super.key,
    this.httpClient,
    this.roomLoader,
    this.contactLoader,
    bool? enabled,
  }) : enabled = enabled ?? kEnableRoomChatDev;

  final http.Client? httpClient;
  final ChatRoomLoader? roomLoader;
  final ChatContactLoader? contactLoader;
  final bool enabled;

  @override
  State<RoomChatScreen> createState() => _RoomChatScreenState();
}

enum _ChatFilter { semua, grup, obrolan }

class _RoomChatScreenState extends State<RoomChatScreen>
    with WidgetsBindingObserver {
  static const String _groupFallbackName = 'Ruang Obrolan Karyawan';
  static const ChatRoom _groupRoom = ChatRoom(
    id: RoomChatService.groupRoomId,
    name: _groupFallbackName,
    isGroup: true,
  );

  List<ChatRoom> _rooms = const <ChatRoom>[_groupRoom];
  List<ChatConversation> _conversations = const <ChatConversation>[];
  bool _isLoading = true;
  String? _error;
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  _ChatFilter _filter = _ChatFilter.semua;
  Timer? _pollingTimer;
  bool _observingLifecycle = false;

  @override
  void initState() {
    super.initState();
    if (!widget.enabled) return;
    WidgetsBinding.instance.addObserver(this);
    _observingLifecycle = true;
    _loadRecent();
    _load();
    _pollingTimer = Timer.periodic(const Duration(seconds: 8), (_) {
      if (mounted) _load(silent: true);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      _loadRecent();
      _load(silent: true);
    }
  }

  @override
  void dispose() {
    if (_observingLifecycle) {
      WidgetsBinding.instance.removeObserver(this);
    }
    _pollingTimer?.cancel();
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

  List<ChatRoom> _mergeGroupInfo(List<ChatRoom> rooms) {
    final Map<String, ChatRoom> existing = <String, ChatRoom>{
      for (final ChatRoom room in _rooms) room.id: room,
    };
    final List<ChatRoom> merged = <ChatRoom>[];
    bool hasGroup = false;
    for (final ChatRoom room in rooms) {
      final ChatRoom? old = existing[room.id];
      ChatRoom next = room;
      if (old != null) {
        next = room.copyWith(
          name: room.name.trim().isEmpty ? old.name : room.name,
          description:
              room.description.trim().isEmpty ? old.description : room.description,
          avatarUrl:
              room.avatarUrl.trim().isEmpty ? old.avatarUrl : room.avatarUrl,
          memberCount: room.memberCount ?? old.memberCount,
          isCreator: room.isCreator || old.isCreator,
          creatorId: room.creatorId ?? old.creatorId,
          lastMessage:
              room.lastMessage.trim().isEmpty ? old.lastMessage : room.lastMessage,
        );
      }
      if (next.isGroup) {
        hasGroup = true;
        if (next.name.trim().isEmpty) {
          next = next.copyWith(name: _groupFallbackName);
        }
      }
      merged.add(next);
    }
    if (!hasGroup) merged.insert(0, _groupRoom);
    return merged;
  }

  Future<void> _load({bool silent = false}) async {
    if (!mounted) return;
    if (!silent) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }
    try {
      final List<ChatRoom> rooms = widget.roomLoader != null
          ? await widget.roomLoader!()
          : await RoomChatService.fetchRooms(client: widget.httpClient);
      if (!mounted) return;
      setState(() {
        _rooms = _mergeGroupInfo(rooms);
        _isLoading = false;
        _error = null;
      });
    } catch (error, stack) {
      debugPrint('Gagal memuat room chat: $error');
      debugPrint('$stack');
      if (!mounted) return;
      if (silent && (_conversations.isNotEmpty || _rooms.isNotEmpty)) {
        return;
      }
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

  Future<void> _hapusObrolan(ChatRoom room) async {
    final String? pilihan = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              ListTile(
                leading: const Icon(Icons.delete_outline_rounded,
                    color: AppColors.danger),
                title: const Text(
                  'Hapus Obrolan',
                  style: TextStyle(
                    color: AppColors.danger,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onTap: () => Navigator.of(context).pop('hapus'),
              ),
              ListTile(
                leading: const Icon(Icons.close_rounded),
                title: const Text('Batalkan'),
                onTap: () => Navigator.of(context).pop('batal'),
              ),
            ],
          ),
        ),
      ),
    );
    if (pilihan != 'hapus' || !mounted) return;
    try {
      await RoomChatService.deleteConversation(
        room.id,
        client: widget.httpClient,
      );
      await RoomChatService.removeConversation(room.id);
      if (!mounted) return;
      setState(() {
        _conversations = _conversations
            .where((ChatConversation c) => c.roomId != room.id)
            .toList();
        _rooms = _rooms.where((ChatRoom r) => r.id != room.id).toList();
      });
      AppToast.success('Obrolan berhasil dihapus');
    } catch (e) {
      if (!mounted) return;
      AppToast.error(e.toString());
    }
  }

  Future<void> _tampilkanMenuTambah() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              ListTile(
                leading: const CircleAvatar(child: Icon(Icons.groups_rounded)),
                title: const Text('Buat Grup'),
                subtitle: const Text('Buat ruang obrolan grup baru'),
                onTap: () async {
                  Navigator.of(context).pop();
                  await _buatGrupBaru();
                },
              ),
              ListTile(
                leading: const CircleAvatar(child: Icon(Icons.chat_rounded)),
                title: const Text('Obrolan Baru'),
                subtitle: const Text('Mulai obrolan pribadi'),
                onTap: () async {
                  Navigator.of(context).pop();
                  await _pilihRekan();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _buatGrupBaru() async {
    final TextEditingController namaController = TextEditingController();
    final String? nama = await showDialog<String>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('Buat Grup'),
        content: TextField(
          controller: namaController,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Nama grup',
            hintText: 'Contoh: Tim HR',
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, namaController.text.trim()),
            child: const Text('Lanjut'),
          ),
        ],
      ),
    );
    if (!mounted || nama == null || nama.isEmpty) return;

    try {
      final List<ChatContact> contacts = widget.contactLoader != null
          ? await widget.contactLoader!()
          : await RoomChatService.fetchContacts(client: widget.httpClient);
      if (!mounted) return;
      final Set<int> selected = <int>{};
      final bool? dibuat = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        backgroundColor: AppColors.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (BuildContext context) => StatefulBuilder(
          builder: (BuildContext context, StateSetter setSheetState) => SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    'Pilih Anggota - $nama',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Flexible(
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: contacts.length,
                      itemBuilder: (BuildContext context, int index) {
                        final ChatContact contact = contacts[index];
                        final bool aktif = selected.contains(contact.userId);
                        final String label = contact.name.isNotEmpty
                            ? contact.name
                            : contact.username;
                        return CheckboxListTile(
                          value: aktif,
                          title: Text(label),
                          subtitle: Text(contact.role),
                          onChanged: (bool? v) {
                            setSheetState(() {
                              if (v == true) {
                                selected.add(contact.userId);
                              } else {
                                selected.remove(contact.userId);
                              }
                            });
                          },
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: selected.isEmpty
                          ? null
                          : () => Navigator.pop(context, true),
                      child: Text('Buat Grup (${selected.length})'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      if (dibuat != true || !mounted) return;
      final ChatRoom room = await RoomChatService.createGroup(
        nama,
        selected.toList(),
        client: widget.httpClient,
      );
      if (!mounted) return;
      await _load();
      await _bukaRoom(room);
    } catch (e) {
      if (!mounted) return;
      AppToast.error(e.toString());
    }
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

  List<ChatRoom> get _groupRooms {
    final String q = _query.toLowerCase();
    return _rooms.where((ChatRoom r) {
      if (!r.isGroup) return false;
      if (q.isEmpty) return true;
      return r.name.toLowerCase().contains(q) ||
          r.lastMessage.toLowerCase().contains(q);
    }).toList();
  }

  List<ChatConversation> get _directItems {
    final Map<String, ChatConversation> byId = <String, ChatConversation>{
      for (final ChatConversation c in _conversations)
        if (!c.isGroup) c.roomId: c,
    };
    for (final ChatRoom room in _rooms.where((ChatRoom r) => !r.isGroup)) {
      final ChatConversation? cached = byId[room.id];
      if (cached == null) {
        byId[room.id] = ChatConversation.fromRoom(
          room,
          lastMessageAt: null,
          unreadCount: 0,
        );
      } else {
        byId[room.id] = cached.copyWith(room: room);
      }
    }
    final List<ChatConversation> items = byId.values.toList()
      ..sort((ChatConversation a, ChatConversation b) {
        final DateTime? at = a.lastMessageAt;
        final DateTime? bt = b.lastMessageAt;
        if (at == null && bt == null) return 0;
        if (at == null) return 1;
        if (bt == null) return -1;
        return bt.compareTo(at);
      });
    if (_query.isEmpty) return items;
    final String q = _query.toLowerCase();
    return items.where((ChatConversation c) {
      return c.displayName.toLowerCase().contains(q) ||
          c.displayRole.toLowerCase().contains(q) ||
          c.displayLastMessage.toLowerCase().contains(q);
    }).toList();
  }

  String _formatErrorMessage(dynamic error) {
    final String message = error.toString().trim();
    final String lower = message.toLowerCase();
    if (message.startsWith('Gagal memuat ruang obrolan') ||
        message.startsWith('Gagal memuat room chat') ||
        message.contains('HTTP')) {
      return message;
    }
    if (lower.contains('socketexception') ||
        lower.contains('connection failed') ||
        lower.contains('timeout') ||
        lower.contains('clientexception')) {
      return 'Gagal memuat room chat: Tidak dapat terhubung ke server. Periksa koneksi internet.';
    }
    return message.isNotEmpty ? 'Gagal memuat room chat: $message' : 'Gagal memuat room chat';
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) {
      return const _RoomChatMaintenanceView();
    }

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
            _buildFilterBar(),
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
      floatingActionButton: Padding(
        padding: const EdgeInsets.only(bottom: 72),
        child: FloatingActionButton(
          onPressed: _tampilkanMenuTambah,
          tooltip: 'Tambah',
          child: const Icon(Icons.add_rounded),
        ),
      ),
    );
  }

  Widget _buildFilterBar() {
    Widget chip(String label, _ChatFilter value) {
      final bool aktif = _filter == value;
      return ChoiceChip(
        label: Text(label),
        selected: aktif,
        onSelected: (_) => setState(() => _filter = value),
        selectedColor: AppColors.primary.withValues(alpha: 0.14),
        labelStyle: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: aktif ? AppColors.primary : AppColors.textSecondary,
        ),
        side: BorderSide(
          color: aktif ? AppColors.primary : AppColors.border,
        ),
        backgroundColor: AppColors.surface,
        showCheckmark: false,
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      child: Row(
        children: <Widget>[
          chip('Semua', _ChatFilter.semua),
          const SizedBox(width: 8),
          chip('Grup', _ChatFilter.grup),
          const SizedBox(width: 8),
          chip('Obrolan', _ChatFilter.obrolan),
        ],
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
    final bool tampilGrup = _filter != _ChatFilter.obrolan;
    final bool tampilObrolan = _filter != _ChatFilter.grup;
    final List<ChatRoom> groups = tampilGrup ? _groupRooms : const <ChatRoom>[];
    final List<ChatConversation> directs =
        tampilObrolan ? _directItems : const <ChatConversation>[];

    if (groups.isEmpty && directs.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 100),
        children: <Widget>[_buildEmptyState()],
      );
    }

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 100),
      children: <Widget>[
        if (groups.isNotEmpty) ...<Widget>[
          _buildSectionHeader('Grup'),
          const SizedBox(height: 10),
          for (final ChatRoom room in groups)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _ConversationCard(
                room: room,
                conversation: _conversations
                    .where((ChatConversation c) => c.roomId == room.id)
                    .cast<ChatConversation?>()
                    .firstWhere((ChatConversation? c) => c != null,
                        orElse: () => null),
                onTap: () => _bukaRoom(room),
              ),
            ),
        ],
        if (groups.isNotEmpty && directs.isNotEmpty) const SizedBox(height: 8),
        if (directs.isNotEmpty) ...<Widget>[
          _buildSectionHeader('Obrolan'),
          const SizedBox(height: 10),
          for (final ChatConversation conversation in directs)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _ConversationCard(
                room: conversation.room,
                conversation: conversation,
                onTap: () => _bukaRoom(conversation.room),
                onLongPress: !conversation.room.isGroup
                    ? () => _hapusObrolan(conversation.room)
                    : null,
              ),
            ),
        ],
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
    this.onLongPress,
  });

  final ChatRoom room;
  final ChatConversation? conversation;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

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
        onLongPress: onLongPress,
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

class _RoomChatMaintenanceView extends StatefulWidget {
  const _RoomChatMaintenanceView();

  @override
  State<_RoomChatMaintenanceView> createState() =>
      _RoomChatMaintenanceViewState();
}

class _RoomChatMaintenanceViewState extends State<_RoomChatMaintenanceView>
    with TickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;
  late final Animation<double> _rotation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 2200),
      vsync: this,
    )..repeat(reverse: true);
    _scale = Tween<double>(begin: 0.88, end: 1.08).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
    _rotation = Tween<double>(begin: -0.06, end: 0.06).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool animasiDimatikan =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: const GlassAppBar(title: Text('Room Chat')),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 32,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    ScaleTransition(
                      scale: animasiDimatikan
                          ? const AlwaysStoppedAnimation<double>(1)
                          : _scale,
                      child: RotationTransition(
                        turns: animasiDimatikan
                            ? const AlwaysStoppedAnimation<double>(0)
                            : _rotation,
                        child: Container(
                          width: 84,
                          height: 84,
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.08),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.build_circle_outlined,
                            size: 44,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'Fitur Sedang Maintenance',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Room Chat sedang dalam perbaikan.\nSilakan coba lagi nanti.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13.5,
                        height: 1.6,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
