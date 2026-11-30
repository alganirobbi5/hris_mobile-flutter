import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../services/room_chat_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_refresh_indicator.dart';
import '../widgets/app_toast.dart';
import '../widgets/glass_app_bar.dart';
import '../widgets/section_card.dart';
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
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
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
      final List<ChatRoom> privateRooms = rooms
          .where((ChatRoom room) => !room.isGroup && room.id != _groupRoom.id)
          .toList();
      final bool hasGroup = rooms.any(
        (ChatRoom room) => room.isGroup || room.id == _groupRoom.id,
      );
      setState(() {
        _rooms = <ChatRoom>[
          if (!hasGroup) _groupRoom,
          ...rooms.where(
            (ChatRoom room) => room.isGroup || room.id == _groupRoom.id,
          ),
          ...privateRooms,
        ];
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Gagal memuat ruang obrolan';
        _isLoading = false;
      });
    }
  }

  Future<void> _bukaRoom(ChatRoom room) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ChatDetailScreen(
          room: room,
          httpClient: widget.httpClient,
        ),
      ),
    );
    if (!mounted) return;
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
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (BuildContext context) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Text(
                  'Chat Rekan Kerja',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                if (contacts.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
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
                        return ListTile(
                          leading: CircleAvatar(
                            backgroundColor:
                                AppColors.primary.withValues(alpha: 0.12),
                            child: Text(
                              contact.name.isEmpty
                                  ? '?'
                                  : contact.name.substring(0, 1).toUpperCase(),
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                          title: Text(
                            contact.name.isEmpty ? contact.username : contact.name,
                          ),
                          subtitle: Text(
                            <String>[
                              if (contact.role.isNotEmpty) contact.role,
                              if (contact.department.isNotEmpty)
                                contact.department,
                            ].join(' • '),
                          ),
                          onTap: () {
                            Navigator.of(context).pop();
                            _bukaRoom(contact.toRoom());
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const GlassAppBar(
        title: Text('Room Chat'),
        showBackButton: false,
      ),
      body: SafeArea(
        top: false,
        child: AppRefreshIndicator(
          onRefresh: _load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 116),
            children: <Widget>[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: AppColors.primaryGradient,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.18),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: const Row(
                  children: <Widget>[
                    Icon(Icons.forum_rounded, size: 30, color: Colors.white),
                    SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Room Chat Karyawan',
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Berbagi informasi dengan rekan kerja dan HR dalam satu perusahaan.',
                            style: TextStyle(fontSize: 11.5, color: Colors.white70),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              if (_isLoading)
                const SectionCard(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 28),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                )
              else ...<Widget>[
                for (final ChatRoom room
                    in _rooms.where((ChatRoom r) => r.isGroup))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _RoomCard(room: room, onTap: () => _bukaRoom(room)),
                  ),
                const SizedBox(height: 6),
                Row(
                  children: <Widget>[
                    const Expanded(
                      child: Text(
                        'Obrolan Pribadi Rekan Kerja',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: _pilihRekan,
                      icon: const Icon(Icons.person_add_alt_1_rounded, size: 17),
                      label: const Text('Chat Rekan Kerja'),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        textStyle: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                if (_error != null)
                  SectionCard(
                    child: Text(
                      _error!,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                for (final ChatRoom room
                    in _rooms.where((ChatRoom r) => !r.isGroup))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _RoomCard(room: room, onTap: () => _bukaRoom(room)),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _RoomCard extends StatelessWidget {
  const _RoomCard({required this.room, required this.onTap});

  final ChatRoom room;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final String nama = room.isGroup
        ? room.name
        : (room.peerName.isEmpty ? room.name : room.peerName);
    final String inisial = nama
        .trim()
        .split(RegExp(r'\s+'))
        .where((String part) => part.isNotEmpty)
        .take(2)
        .map((String part) => part[0].toUpperCase())
        .join();
    final bool grup = room.isGroup;
    return SectionCard(
      padding: const EdgeInsets.all(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Row(
          children: <Widget>[
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                gradient: grup ? AppColors.primaryGradient : null,
                color: grup ? null : AppColors.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Center(
                child: grup
                    ? const Icon(Icons.groups_rounded,
                        color: Colors.white, size: 23)
                    : Text(
                        inisial.isEmpty ? '?' : inisial,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primary,
                        ),
                      ),
              ),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Flexible(
                        child: Text(
                          nama,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      if (!grup && room.peerRole.isNotEmpty) ...<Widget>[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.field,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            room.peerRole.toUpperCase(),
                            style: const TextStyle(
                              fontSize: 8.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    room.lastMessage.isEmpty
                        ? (grup ? 'Grup karyawan & HR' : 'Mulai percakapan')
                        : room.lastMessage,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: AppColors.field,
                borderRadius: BorderRadius.circular(9),
              ),
              child: const Icon(
                Icons.arrow_forward_ios_rounded,
                size: 13,
                color: AppColors.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
