import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../services/app_session.dart';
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
  List<ChatRoom> _recentRooms = const <ChatRoom>[];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadRecent();
    _load();
  }

  Future<String> _recentKey() async {
    final int? uid = await AppSession.resolveUserId();
    final String role = (await AppSession.resolveRole()) ?? 'user';
    return 'room_chat_recent_${uid ?? role}';
  }

  Future<void> _loadRecent() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String raw = prefs.getString(await _recentKey()) ?? '[]';
      final dynamic decoded = jsonDecode(raw);
      if (decoded is! List) return;
      final List<ChatRoom> rooms = <ChatRoom>[];
      for (final dynamic item in decoded) {
        if (item is! Map) continue;
        final Map<String, dynamic> m = Map<String, dynamic>.from(item);
        final String id = (m['id'] ?? '').toString();
        if (id.isEmpty || id == _groupRoom.id) continue;
        rooms.add(
          ChatRoom(
            id: id,
            name: (m['name'] ?? '').toString(),
            peerName: (m['peerName'] ?? '').toString(),
            peerRole: (m['peerRole'] ?? '').toString(),
            peerEmployeeId: int.tryParse((m['peerEmployeeId'] ?? '').toString()),
            lastMessage: (m['lastMessage'] ?? '').toString(),
          ),
        );
      }
      if (!mounted) return;
      setState(() => _recentRooms = rooms);
    } catch (_) {}
  }

  Future<void> _saveRecent() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final List<Map<String, dynamic>> data = _recentRooms
          .take(30)
          .map(
            (ChatRoom r) => <String, dynamic>{
              'id': r.id,
              'name': r.name,
              'peerName': r.peerName,
              'peerRole': r.peerRole,
              'peerEmployeeId': r.peerEmployeeId,
              'lastMessage': r.lastMessage,
            },
          )
          .toList();
      await prefs.setString(await _recentKey(), jsonEncode(data));
    } catch (_) {}
  }

  Future<void> _addRecent(ChatRoom room) async {
    if (room.isGroup || room.id == _groupRoom.id) return;
    final List<ChatRoom> next = <ChatRoom>[
      room,
      ..._recentRooms.where((ChatRoom r) => r.id != room.id),
    ];
    if (!mounted) return;
    setState(() => _recentRooms = next);
    await _saveRecent();
  }

  List<ChatRoom> get _privateRooms {
    final List<ChatRoom> all = <ChatRoom>[
      ..._rooms.where((ChatRoom r) => !r.isGroup),
      ..._recentRooms,
    ];
    final Map<String, ChatRoom> byId = <String, ChatRoom>{};
    for (final ChatRoom r in all) {
      final ChatRoom? prev = byId[r.id];
      if (prev == null) {
        byId[r.id] = r;
      } else if (r.lastMessage.isNotEmpty && prev.lastMessage.isEmpty) {
        byId[r.id] = r;
      }
    }
    final List<ChatRoom> list = byId.values.toList();
    final List<ChatRoom> ordered = <ChatRoom>[];
    for (final ChatRoom r in _recentRooms) {
      final ChatRoom? v = byId.remove(r.id);
      if (v != null) ordered.add(v);
    }
    ordered.addAll(byId.values.where((ChatRoom r) => r.lastMessage.isNotEmpty));
    ordered.addAll(
      byId.values.where((ChatRoom r) => r.lastMessage.isEmpty),
    );
    final Set<String> seen = <String>{};
    return list.where((ChatRoom r) => seen.add(r.id)).toList()
      ..sort((ChatRoom a, ChatRoom b) {
        final int ai = _recentRooms.indexWhere((ChatRoom r) => r.id == a.id);
        final int bi = _recentRooms.indexWhere((ChatRoom r) => r.id == b.id);
        if (ai >= 0 && bi >= 0) return ai.compareTo(bi);
        if (ai >= 0) return -1;
        if (bi >= 0) return 1;
        return 0;
      });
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
    await _addRecent(room);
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
                          onTap: () async {
                            Navigator.of(context).pop();
                            await _bukaRoom(contact.toRoom());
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
      backgroundColor: const Color(0xFFF6F5FF),
      appBar: const GlassAppBar(
        title: Text('Room Chat'),
        showBackButton: false,
      ),
      body: SafeArea(
        top: false,
          child: AppRefreshIndicator(
          onRefresh: () async {
            await _loadRecent();
            await _load();
          },

          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 116),
            children: <Widget>[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: <Color>[Color(0xFF5B4BDB), Color(0xFF8A7BFF)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.28),
                      blurRadius: 22,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Row(
                  children: <Widget>[
                    Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Icon(Icons.forum_rounded, size: 30, color: Colors.white),
                    ),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Room Chat Karyawan',
                            style: TextStyle(
                              fontSize: 20,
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
                const SizedBox(height: 4),
                const Text(
                  'Riwayat obrolan terakhir ditampilkan di sini.',
                  style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 8),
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
                for (final ChatRoom room in _privateRooms)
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
    return Container(
      margin: EdgeInsets.zero,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.06),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: <Widget>[
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  gradient: grup ? AppColors.primaryGradient : null,
                  color: grup ? null : AppColors.primary.withValues(alpha: 0.1),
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
    ),
  );
  }
}
