import 'dart:async';
import 'dart:convert';
import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/api_config.dart';
import '../models/chat_conversation.dart';
import '../models/chat_room.dart';
import '../services/app_session.dart';
import '../services/room_chat_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_toast.dart';
import '../widgets/lampiran_preview.dart';

class GroupInfoResult {
  const GroupInfoResult({this.room, this.leftGroup = false});
  final ChatRoom? room;
  final bool leftGroup;
}

class GroupInfoScreen extends StatefulWidget {
  const GroupInfoScreen({super.key, required this.room, this.httpClient});

  final ChatRoom room;
  final http.Client? httpClient;

  @override
  State<GroupInfoScreen> createState() => _GroupInfoScreenState();
}

enum _GroupTab { users, media, setting }
enum _MediaSub { links, photo, video, docs }

class _StorageItem {
  _StorageItem({required this.key, required this.label, required this.bytes});
  final String key;
  final String label;
  final int bytes;
  bool selected = false;
}

class _GroupInfoScreenState extends State<GroupInfoScreen> {
  static const List<Color> _palette = <Color>[
    Color(0xFF0F766E), Color(0xFF4338CA), Color(0xFFEA580C), Color(0xFF7E22CE),
    Color(0xFF059669), Color(0xFF991B1B), Color(0xFF1D4ED8), Color(0xFF92400E),
    Color(0xFFBE185D), Color(0xFF0E7490), Color(0xFF4D7C0F), Color(0xFF6D28D9),
    Color(0xFFB45309), Color(0xFF334155),
  ];

  late ChatRoom _room;
  _GroupTab _activeTab = _GroupTab.users;
  _MediaSub _mediaSub = _MediaSub.links;
  bool _loading = true;
  bool _loadingMessages = true;
  bool _loadingStorage = false;
  bool _isHr = false;
  List<ChatContact> _members = const <ChatContact>[];
  List<ChatMessage> _messages = const <ChatMessage>[];
  bool _showAllMembers = false;
  final TextEditingController _memberSearch = TextEditingController();
  String _memberQuery = '';
  List<_StorageItem> _storageItems = const <_StorageItem>[];
  int? _currentUserId;

  bool get _canManageGroup => _room.isCreator || _isHr;

  @override
  void initState() {
    super.initState();
    _room = widget.room;
    _load();
  }

  @override
  void dispose() {
    _memberSearch.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    _currentUserId ??= await AppSession.resolveUserId();
    final String? role = await AppSession.resolveRole();
    _isHr = AppSession.isHrRole(role);
    await _refreshGroupInfoFromServer();
    await _refreshMembersFromServer();
    if (mounted) setState(() => _loading = false);
    _loadMessages();
  }

  Future<void> _refreshGroupInfoFromServer() async {
    final Map<String, dynamic> info =
        await RoomChatService.fetchGroupInfo(_room.id, client: widget.httpClient);
    if (!mounted || info.isEmpty) return;
    _applyRoomInfo(info);
    await _syncConversation();
  }

  Future<void> _refreshMembersFromServer() async {
    final List<ChatContact> members =
        await RoomChatService.fetchGroupMembers(_room.id, client: widget.httpClient);
    if (!mounted) return;
    setState(() {
      _members = members;
      _room = _copyRoom(memberCount: members.length);
    });
    await _syncConversation();
  }

  Future<void> _syncConversation() async {
    await RoomChatService.saveConversation(
      ChatConversation.fromRoom(_room, lastMessageAt: DateTime.now(), unreadCount: 0),
    );
  }

  void _applyRoomInfo(Map<String, dynamic> info) {
    final ChatRoom p = ChatRoom.fromJson(info);
    setState(() {
      _room = _room.copyWith(
        id: p.id.isNotEmpty ? p.id : _room.id,
        name: p.name.trim().isNotEmpty ? p.name : _room.name,
        description: p.description,
        memberCount: p.memberCount ?? _room.memberCount,
        isCreator: p.isCreator || _room.isCreator,
        avatarUrl: p.avatarUrl,
        creatorId: p.creatorId ?? _room.creatorId,
        isGroup: true,
      );
    });
  }

  Future<void> _loadMessages() async {
    setState(() => _loadingMessages = true);
    try {
      final List<ChatMessage> msgs = await RoomChatService.fetchMessages(_room.id, client: widget.httpClient);
      if (mounted) setState(() { _messages = msgs; _loadingMessages = false; });
    } catch (_) {
      if (mounted) setState(() => _loadingMessages = false);
    }
  }

  String _initials(String name) {
    final String n = name.trim();
    if (n.isEmpty) return '?';
    return n.split(RegExp(r'\s+')).where((String p) => p.isNotEmpty).take(2).map((String p) => p[0].toUpperCase()).join();
  }

  Future<Color> _memberColor(ChatContact c) async {
    final String key = c.userId > 0 ? c.userId.toString() : 'name:${c.name.toLowerCase()}';
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String prefKey = 'group_sender_color_$key';
    final int? stored = prefs.getInt(prefKey);
    if (stored != null) return Color(stored);
    final Color picked = _palette[key.hashCode.abs() % _palette.length];
    await prefs.setInt(prefKey, picked.toARGB32());
    return picked;
  }

  void _popResult({bool leftGroup = false}) {
    Navigator.of(context).pop(GroupInfoResult(room: _room, leftGroup: leftGroup));
  }

  Future<void> _editName() async {
    final TextEditingController ctrl = TextEditingController(text: _room.name);
    final String? result = await showDialog<String>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('Ubah Nama Grup'),
        content: TextField(controller: ctrl, maxLength: 80, decoration: const InputDecoration(hintText: 'Nama grup')),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(context, ctrl.text.trim()), child: const Text('Simpan')),
        ],
      ),
    );
    if (result == null || result.isEmpty || !mounted) return;
    try {
      await RoomChatService.updateGroupInfo(_room.id, name: result, client: widget.httpClient);
      await _refreshGroupInfoFromServer();
      if (!mounted) return;
      AppToast.success('Nama grup diperbarui');
    } catch (e) {
      if (mounted) AppToast.error(e.toString());
    }
  }

  Future<void> _editDescription() async {
    final TextEditingController ctrl = TextEditingController(text: _room.description);
    final String? result = await showDialog<String>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('Ubah Deskripsi Grup'),
        content: TextField(controller: ctrl, maxLines: 4, decoration: const InputDecoration(hintText: 'Deskripsi grup')),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(context, ctrl.text.trim()), child: const Text('Simpan')),
        ],
      ),
    );
    if (result == null || !mounted) return;
    try {
      await RoomChatService.updateGroupInfo(_room.id, description: result, client: widget.httpClient);
      await _refreshGroupInfoFromServer();
      if (!mounted) return;
      AppToast.success('Deskripsi grup diperbarui');
    } catch (e) {
      if (mounted) AppToast.error(e.toString());
    }
  }

  Future<void> _changeAvatar() async {
    try {
      final XFile? file = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85, maxWidth: 1024);
      if (file == null) return;
      final Uint8List bytes = await file.readAsBytes();
      final String b64 = base64Encode(bytes);
      await RoomChatService.updateGroupInfo(_room.id, avatarBase64: b64, client: widget.httpClient);
      await _refreshGroupInfoFromServer();
      if (!mounted) return;
      AppToast.success('Foto grup diperbarui');
    } catch (e) {
      if (mounted) AppToast.error(e.toString());
    }
  }

  ChatRoom _copyRoom({String? name, String? description, String? avatarUrl, int? memberCount}) {
    return ChatRoom(
      id: _room.id, name: name ?? _room.name, peerName: _room.peerName, peerRole: _room.peerRole,
      peerEmployeeId: _room.peerEmployeeId, lastMessage: _room.lastMessage, isGroup: true,
      description: description ?? _room.description, memberCount: memberCount ?? _room.memberCount, isCreator: _room.isCreator,
      avatarUrl: avatarUrl ?? _room.avatarUrl, creatorId: _room.creatorId,
    );
  }

  Future<void> _addUser() async {
    try {
      final List<ChatContact> contacts = await RoomChatService.fetchContacts(client: widget.httpClient);
      if (!mounted) return;
      final Set<int> existing = _members.map((ChatContact c) => c.userId).toSet();
      final List<ChatContact> available = contacts.where((ChatContact c) => !existing.contains(c.userId)).toList();
      final Set<int> selected = <int>{};
      String query = '';
      final bool? ok = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        backgroundColor: AppColors.surface,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
        builder: (BuildContext context) => StatefulBuilder(
          builder: (BuildContext context, StateSetter setSheet) {
            final List<ChatContact> filtered = query.trim().isEmpty
                ? available
                : available.where((ChatContact c) {
                    final String q = query.toLowerCase();
                    return c.name.toLowerCase().contains(q) || c.username.toLowerCase().contains(q) || c.role.toLowerCase().contains(q);
                  }).toList();
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
                child: SizedBox(
                  height: MediaQuery.of(context).size.height * 0.72,
                  child: Column(
                    children: <Widget>[
                      const Text('Tambah Anggota', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 12),
                      TextField(
                        onChanged: (String v) => setSheet(() => query = v),
                        decoration: InputDecoration(
                          hintText: 'Cari user...',
                          prefixIcon: const Icon(Icons.search),
                          isDense: true,
                          filled: true,
                          fillColor: AppColors.field,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Expanded(
                        child: filtered.isEmpty
                            ? const Center(child: Text('Tidak ada user tersedia', style: TextStyle(color: AppColors.textSecondary)))
                            : ListView.builder(
                                itemCount: filtered.length,
                                itemBuilder: (BuildContext context, int index) {
                                  final ChatContact c = filtered[index];
                                  final bool aktif = selected.contains(c.userId);
                                  final String subtitle = <String>[
                                    if (c.username.isNotEmpty) '@${c.username}',
                                    if (c.role.isNotEmpty) c.role,
                                  ].join(' \u2022 ');
                                  return CheckboxListTile(
                                    value: aktif,
                                    title: Text(c.name.isNotEmpty ? c.name : c.username),
                                    subtitle: Text(subtitle.isEmpty ? '-' : subtitle),
                                    onChanged: (bool? v) => setSheet(() {
                                      if (v == true) { selected.add(c.userId); } else { selected.remove(c.userId); }
                                    }),
                                  );
                                },
                              ),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: selected.isEmpty ? null : () => Navigator.pop(context, true),
                          child: Text('Tambah (${selected.length})'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      );
      if (ok != true || !mounted) return;
      await RoomChatService.addGroupMembers(_room.id, selected.toList(), client: widget.httpClient);
      await _refreshMembersFromServer();
      await _refreshGroupInfoFromServer();
      if (!mounted) return;
      AppToast.success('Anggota ditambahkan');
    } catch (e) {
      if (mounted) AppToast.error(e.toString());
    }
  }

  Future<void> _confirmRemoveMember(ChatContact member) async {
    if (!_canManageGroup) return;
    if (_currentUserId != null && member.userId == _currentUserId) return;
    final String nama = member.name.isNotEmpty ? member.name : member.username;
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('Keluarkan Anggota'),
        content: Text('Keluarkan $nama dari grup?'),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Keluarkan'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await RoomChatService.removeGroupMember(_room.id, member.userId, client: widget.httpClient);
      await _refreshMembersFromServer();
      await _refreshGroupInfoFromServer();
      if (!mounted) return;
      AppToast.success('$nama dikeluarkan dari grup');
    } catch (e) {
      if (mounted) AppToast.error(e.toString());
    }
  }

  Future<void> _leaveGroup() async {
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('Keluar dari Grup'),
        content: const Text('Anda yakin ingin keluar dari grup ini?'),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Keluar')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await RoomChatService.leaveGroup(_room.id, client: widget.httpClient);
      await RoomChatService.removeConversation(_room.id);
      if (!mounted) return;
      AppToast.success('Anda keluar dari grup');
      _popResult(leftGroup: true);
    } catch (e) {
      if (mounted) AppToast.error(e.toString());
    }
  }

  Future<void> _exportChat() async {
    try {
      final String text = await RoomChatService.exportChat(_room.id, client: widget.httpClient);
      final String safeName = _room.name.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
      final String fileName = 'chat_$safeName.txt';
      final Uint8List bytes = Uint8List.fromList(utf8.encode(text));
      if (!mounted) return;
      await LampiranViewer.unduhBytes(context: context, bytes: bytes, fileName: fileName, mime: 'text/plain');
      if (mounted) AppToast.success('Chat diekspor');
    } catch (e) {
      if (mounted) AppToast.error(e.toString());
    }
  }

  Future<void> _loadStorageItems() async {
    setState(() => _loadingStorage = true);
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final List<_StorageItem> items = <_StorageItem>[];
      for (final String k in prefs.getKeys()) {
        if (k.startsWith('room_chat_${_room.id}') || k.startsWith('room_chat_${_room.id}_')) {
          final Object? v = prefs.get(k);
          final int bytes = v is String ? utf8.encode(v).length : 0;
          items.add(_StorageItem(key: k, label: 'Cache percakapan: ${k.split('_').last}', bytes: bytes));
        } else if (k.startsWith('group_sender_color_')) {
          final Object? v = prefs.get(k);
          final int bytes = v is String ? utf8.encode(v).length : 4;
          items.add(_StorageItem(key: k, label: 'Cache warna anggota', bytes: bytes));
        }
      }
      final int imageCacheBytes = (PaintingBinding.instance.imageCache.currentSizeBytes);
      items.insert(0, _StorageItem(key: '__image_cache__', label: 'Cache gambar/media lokal', bytes: imageCacheBytes));
      if (mounted) setState(() { _storageItems = items; _loadingStorage = false; });
    } catch (_) {
      if (mounted) setState(() { _storageItems = <_StorageItem>[]; _loadingStorage = false; });
    }
  }

  Future<void> _clearSelectedStorage() async {
    final List<_StorageItem> selected = _storageItems.where((_StorageItem i) => i.selected).toList();
    if (selected.isEmpty) {
      AppToast.error('Pilih item yang ingin dihapus');
      return;
    }
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('Hapus Item Terpilih'),
        content: Text('Hapus ${selected.length} item cache lokal di perangkat ini?'),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Hapus')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      for (final _StorageItem item in selected) {
        if (item.key == '__image_cache__') {
          PaintingBinding.instance.imageCache.clear();
          PaintingBinding.instance.imageCache.clearLiveImages();
        } else {
          await prefs.remove(item.key);
        }
      }
      if (!mounted) return;
      AppToast.success('Item terpilih dihapus');
      await _loadStorageItems();
    } catch (e) {
      if (mounted) AppToast.error(e.toString());
    }
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context) {
    final int memberCount = _members.isNotEmpty ? _members.length : (_room.memberCount ?? 0);
    final double topPad = MediaQuery.of(context).padding.top;
    final double minExtent = kToolbarHeight + topPad;
    const double maxExtent = 360;
    return Scaffold(
      backgroundColor: AppColors.background,
      body: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        slivers: <Widget>[
          SliverPersistentHeader(
            pinned: true,
            delegate: _WhatsAppGroupHeaderDelegate(
              minExtentHeight: minExtent,
              maxExtentHeight: maxExtent,
              topPad: topPad,
              room: _room,
              memberCount: memberCount,
              onBack: _popResult,
              onEditName: _editName,
              onEditDescription: _editDescription,
              onChangeAvatar: _changeAvatar,
              avatarBuilder: _groupAvatar,
              avatarWithCameraBuilder: _avatarWithCamera,
            ),
          ),
          SliverToBoxAdapter(child: _buildTabs()),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            sliver: SliverToBoxAdapter(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: MediaQuery.of(context).size.height),
                child: _buildTabContent(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _groupAvatar({required double size, required double radius}) {
    final Widget fallback = Container(
      width: size, height: size,
      decoration: BoxDecoration(gradient: AppColors.primaryGradient, borderRadius: BorderRadius.circular(radius)),
      child: Icon(Icons.groups_rounded, color: Colors.white, size: size * 0.5),
    );
    if (_room.avatarUrl.isEmpty) return fallback;
    final String url = _room.avatarUrl.startsWith('data:')
        ? _room.avatarUrl
        : ApiConfig.secureWebUrl(_room.avatarUrl);
    if (url.startsWith('data:')) {
      try {
        final String b64 = url.split(',').last;
        return ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: Image.memory(base64Decode(b64), width: size, height: size, fit: BoxFit.cover, errorBuilder: (_, _, _) => fallback),
        );
      } catch (_) {
        return fallback;
      }
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Image.network(url, width: size, height: size, fit: BoxFit.cover, errorBuilder: (_, _, _) => fallback),
    );
  }

  Widget _avatarWithCamera() {
    return Stack(
      clipBehavior: Clip.none,
      children: <Widget>[
        _groupAvatar(size: 92, radius: 46),
        Positioned(
          right: -2, bottom: -2,
          child: Material(
            color: AppColors.primary,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: _changeAvatar,
              child: const Padding(padding: EdgeInsets.all(7), child: Icon(Icons.camera_alt_rounded, size: 18, color: Colors.white)),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTabs() {
    Widget tab(String label, _GroupTab t) {
      final bool active = _activeTab == t;
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: FilledButton.tonal(
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
              backgroundColor: active ? AppColors.primary.withValues(alpha: 0.14) : AppColors.field,
              foregroundColor: active ? AppColors.primary : AppColors.textSecondary,
            ),
            onPressed: () => setState(() => _activeTab = t),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13), maxLines: 1),
            ),
          ),
        ),
      );
    }
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 12),
      child: Row(children: <Widget>[tab('Users', _GroupTab.users), tab('Media & Links', _GroupTab.media), tab('Setting', _GroupTab.setting)]),
    );
  }

  Widget _buildTabContent() {
    switch (_activeTab) {
      case _GroupTab.users:
        return _buildUsersTab();
      case _GroupTab.media:
        return _buildMediaTab();
      case _GroupTab.setting:
        return _buildSettingTab();
    }
  }

  Widget _buildUsersTab() {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    final List<ChatContact> filtered = _showAllMembers && _memberQuery.trim().isNotEmpty
        ? _members.where((ChatContact c) {
            final String q = _memberQuery.trim().toLowerCase();
            return c.name.toLowerCase().contains(q) ||
                c.username.toLowerCase().contains(q) ||
                c.role.toLowerCase().contains(q);
          }).toList()
        : _members;
    final List<ChatContact> visible = _showAllMembers ? filtered : filtered.take(5).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (_canManageGroup)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(onPressed: _addUser, icon: const Icon(Icons.person_add_alt_1_rounded), label: const Text('Add User')),
            ),
          ),
        if (_showAllMembers)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: TextField(
              controller: _memberSearch,
              onChanged: (String v) => setState(() => _memberQuery = v),
              decoration: InputDecoration(
                hintText: 'Cari anggota...',
                prefixIcon: const Icon(Icons.search),
                isDense: true,
                filled: true,
                fillColor: AppColors.field,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),
          ),
        if (visible.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Center(
              child: Text(
                'Belum ada anggota ditemukan',
                style: TextStyle(color: AppColors.textSecondary),
                textAlign: TextAlign.center,
              ),
            ),
          )
        else
          for (final ChatContact c in visible) _memberTile(c),
        if (!_showAllMembers && _members.length > 5)
          TextButton(
            onPressed: () => setState(() => _showAllMembers = true),
            child: Text('See All (Lihat Semua Anggota ${_members.length})'),
          ),
        if (_showAllMembers && _members.length > 5)
          TextButton(
            onPressed: () => setState(() {
              _showAllMembers = false;
              _memberQuery = '';
              _memberSearch.clear();
            }),
            child: const Text('Tampilkan Lebih Sedikit'),
          ),
      ],
    );
  }

  Widget _memberTile(ChatContact c) {
    final bool isCreator = _room.creatorId != null && c.userId == _room.creatorId;
    final bool canRemove = _canManageGroup && (_currentUserId == null || c.userId != _currentUserId) && !isCreator;
    final String nama = c.name.isNotEmpty ? c.name : c.username;
    final String subtitle = <String>[
      if (c.username.isNotEmpty) '@${c.username}',
      if (c.role.isNotEmpty) c.role,
    ].join(' \u2022 ');
    return FutureBuilder<Color>(
      future: _memberColor(c),
      builder: (BuildContext context, AsyncSnapshot<Color> snap) {
        final Color color = snap.data ?? AppColors.primary;
        return ListTile(
          contentPadding: EdgeInsets.zero,
          onLongPress: canRemove ? () => _confirmRemoveMember(c) : null,
          leading: CircleAvatar(backgroundColor: color.withValues(alpha: 0.14), child: Text(_initials(nama), style: TextStyle(color: color, fontWeight: FontWeight.w800))),
          title: Text(nama, style: TextStyle(color: color, fontWeight: FontWeight.w700)),
          subtitle: Text(subtitle.isEmpty ? '-' : subtitle),
          trailing: isCreator ? const Chip(label: Text('Pembuat Grup', style: TextStyle(fontSize: 10))) : null,
        );
      },
    );
  }

  List<String> _extractLinks(String text) {
    final RegExp re = RegExp(r'((?:https?:\/\/|www\.)[^\s]+)', caseSensitive: false);
    return re.allMatches(text).map((RegExpMatch m) => m.group(0)!).toList();
  }

  Widget _buildMediaTab() {
    if (_loadingMessages) return const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()));
    final List<String> links = <String>[];
    for (final ChatMessage m in _messages) {
      links.addAll(_extractLinks(m.message));
    }
    final List<ChatMessage> photos = _messages.where((ChatMessage m) => (m.attachment?.mime ?? '').startsWith('image/')).toList();
    final List<ChatMessage> videos = _messages.where((ChatMessage m) => (m.attachment?.mime ?? '').startsWith('video/')).toList();
    final List<ChatMessage> docs = _messages.where((ChatMessage m) {
      final String mime = m.attachment?.mime ?? '';
      return m.attachment != null && !mime.startsWith('image/') && !mime.startsWith('video/');
    }).toList();

    Widget sub(String label, _MediaSub s) {
      final bool active = _mediaSub == s;
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: ChoiceChip(
            label: FittedBox(fit: BoxFit.scaleDown, child: Text(label)),
            selected: active,
            onSelected: (_) => setState(() => _mediaSub = s),
            showCheckmark: false,
          ),
        ),
      );
    }

    return Column(
      children: <Widget>[
        Row(children: <Widget>[sub('Links', _MediaSub.links), sub('Photo', _MediaSub.photo), sub('Video', _MediaSub.video), sub('Docs', _MediaSub.docs)]),
        const SizedBox(height: 12),
        if (_mediaSub == _MediaSub.links) _linksList(links),
        if (_mediaSub == _MediaSub.photo) _photoGrid(photos),
        if (_mediaSub == _MediaSub.video) _fileList(videos, Icons.video_file_rounded, emptyText: 'Belum ada video'),
        if (_mediaSub == _MediaSub.docs) _fileList(docs, Icons.insert_drive_file_rounded, emptyText: 'Belum ada docs'),
      ],
    );
  }

  Widget _linksList(List<String> links) {
    if (links.isEmpty) return const Padding(padding: EdgeInsets.all(20), child: Text('Belum ada link', style: TextStyle(color: AppColors.textSecondary)));
    return Column(
      children: links.map((String raw) {
        final String href = raw.toLowerCase().startsWith('http') ? raw : 'https://$raw';
        return ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.link_rounded, color: AppColors.primary),
          title: Text(raw, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.primary, decoration: TextDecoration.underline)),
          onTap: () async {
            final Uri? uri = Uri.tryParse(href);
            if (uri != null) await launchUrl(uri, mode: LaunchMode.externalApplication);
          },
        );
      }).toList(),
    );
  }

  Widget _photoGrid(List<ChatMessage> photos) {
    if (photos.isEmpty) return const Padding(padding: EdgeInsets.all(20), child: Text('Belum ada foto', style: TextStyle(color: AppColors.textSecondary)));
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, crossAxisSpacing: 6, mainAxisSpacing: 6),
      itemCount: photos.length,
      itemBuilder: (BuildContext context, int index) {
        final ChatAttachment a = photos[index].attachment!;
        return GestureDetector(
          onTap: () => LampiranViewer.buka(context, sumber: a.url, namaFile: a.fileName, mime: a.mime),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.network(ApiConfig.resolveFileUrl(a.url), headers: ApiConfig.fileHeaders(AppSession.token), fit: BoxFit.cover, errorBuilder: (_, _, _) => Container(color: AppColors.field, child: const Icon(Icons.broken_image_outlined))),
          ),
        );
      },
    );
  }

  Widget _fileList(List<ChatMessage> items, IconData icon, {String emptyText = 'Belum ada file'}) {
    if (items.isEmpty) return Padding(padding: const EdgeInsets.all(20), child: Text(emptyText, style: const TextStyle(color: AppColors.textSecondary)));
    return Column(
      children: items.map((ChatMessage m) {
        final ChatAttachment a = m.attachment!;
        return ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(icon, color: AppColors.primary),
          title: Text(a.fileName, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(a.mime.isNotEmpty ? a.mime : 'File'),
          trailing: IconButton(icon: const Icon(Icons.open_in_new_rounded), onPressed: () => LampiranViewer.buka(context, sumber: a.url, namaFile: a.fileName, mime: a.mime)),
        );
      }).toList(),
    );
  }

  Widget _buildSettingTab() {
    return Column(
      children: <Widget>[
        _settingTile(
          icon: Icons.storage_rounded,
          title: 'Manage Storage',
          subtitle: 'Pilih media & file lokal yang ingin dihapus dari perangkat ini',
          onTap: () async {
            await _loadStorageItems();
            if (!mounted) return;
            await _showManageStorageDialog();
          },
        ),
        _settingTile(icon: Icons.download_rounded, title: 'Export Chat', subtitle: 'Unduh riwayat chat grup sebagai .txt', onTap: _exportChat),
        _settingTile(icon: Icons.exit_to_app_rounded, title: 'Leave Grup', subtitle: 'Keluar dari grup ini', danger: true, onTap: _leaveGroup),
      ],
    );
  }

  Future<void> _showManageStorageDialog() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (BuildContext context) => StatefulBuilder(
        builder: (BuildContext context, StateSetter setSheet) {
          final int selectedCount = _storageItems.where((_StorageItem i) => i.selected).length;
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Text('Manage Storage', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  const Text('Pilih item lokal yang ingin dihapus dari perangkat/akun ini.', style: TextStyle(color: AppColors.textSecondary)),
                  const SizedBox(height: 12),
                  if (_loadingStorage)
                    const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator()))
                  else if (_storageItems.isEmpty)
                    const Padding(padding: EdgeInsets.all(20), child: Text('Tidak ada item cache lokal.', style: TextStyle(color: AppColors.textSecondary)))
                  else
                    Flexible(
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: _storageItems.length,
                        itemBuilder: (BuildContext context, int index) {
                          final _StorageItem item = _storageItems[index];
                          return CheckboxListTile(
                            value: item.selected,
                            contentPadding: EdgeInsets.zero,
                            title: Text(item.label),
                            subtitle: Text(_formatBytes(item.bytes)),
                            onChanged: (bool? v) => setSheet(() => item.selected = v ?? false),
                          );
                        },
                      ),
                    ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: selectedCount == 0 ? null : () async {
                        Navigator.pop(context);
                        await _clearSelectedStorage();
                      },
                      icon: const Icon(Icons.delete_outline),
                      label: Text('Hapus Terpilih ($selectedCount)'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _settingTile({required IconData icon, required String title, required String subtitle, VoidCallback? onTap, bool danger = false}) {
    final Color color = danger ? AppColors.danger : AppColors.textPrimary;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: AppColors.border)),
      child: ListTile(
        onTap: onTap,
        leading: Icon(icon, color: danger ? AppColors.danger : AppColors.primary),
        title: Text(title, style: TextStyle(fontWeight: FontWeight.w700, color: color)),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right_rounded),
      ),
    );
  }
}

class _WhatsAppGroupHeaderDelegate extends SliverPersistentHeaderDelegate {
  _WhatsAppGroupHeaderDelegate({
    required this.minExtentHeight,
    required this.maxExtentHeight,
    required this.topPad,
    required this.room,
    required this.memberCount,
    required this.onBack,
    required this.onEditName,
    required this.onEditDescription,
    required this.onChangeAvatar,
    required this.avatarBuilder,
    required this.avatarWithCameraBuilder,
  });

  final double minExtentHeight;
  final double maxExtentHeight;
  final double topPad;
  final ChatRoom room;
  final int memberCount;
  final VoidCallback onBack;
  final VoidCallback onEditName;
  final VoidCallback onEditDescription;
  final VoidCallback onChangeAvatar;
  final Widget Function({required double size, required double radius}) avatarBuilder;
  final Widget Function() avatarWithCameraBuilder;

  @override
  double get minExtent => minExtentHeight;

  @override
  double get maxExtent => maxExtentHeight;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    final double t = ((shrinkOffset) / (maxExtent - minExtent)).clamp(0.0, 1.0);
    final double width = MediaQuery.of(context).size.width;
    final double avatarSize = lerpDouble(92, 36, t)!;
    final double avatarRadius = avatarSize / 2;
    final double avatarLeft = lerpDouble((width - avatarSize) / 2, 52, t)!;
    final double avatarTop = lerpDouble(topPad + 56, topPad + 10, t)!;
    final double nameSize = lerpDouble(20, 17, t)!;
    final double nameLeft = lerpDouble(20, 98, t)!;
    final double nameTop = lerpDouble(topPad + 168, topPad + 16, t)!;
    final double nameWidth = lerpDouble(width - 40, width - 114, t)!;
    final double fade = (1.0 - t * 2.0).clamp(0.0, 1.0);
    final bool showExpandedDetails = fade > 0.01;

    return Container(
      color: Colors.white,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Positioned(
            top: topPad + 4,
            left: 4,
            child: IconButton(icon: const Icon(Icons.arrow_back, color: AppColors.textPrimary), onPressed: onBack),
          ),
          Positioned(
            left: avatarLeft,
            top: avatarTop,
            child: SizedBox(
              width: avatarSize,
              height: avatarSize,
              child: Stack(
                clipBehavior: Clip.none,
                children: <Widget>[
                  avatarBuilder(size: avatarSize, radius: avatarRadius),
                  Positioned(
                    right: lerpDouble(-2, -1, t)!,
                    bottom: lerpDouble(-2, -1, t)!,
                    child: Opacity(
                      opacity: (1.0 - t * 2.5).clamp(0.0, 1.0),
                      child: IgnorePointer(
                        ignoring: t > 0.4,
                        child: Material(
                          color: AppColors.primary,
                          shape: const CircleBorder(),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: onChangeAvatar,
                            child: Padding(
                              padding: EdgeInsets.all(lerpDouble(7, 3, t)!),
                              child: Icon(Icons.camera_alt_rounded, size: lerpDouble(18, 10, t)!, color: Colors.white),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: nameLeft,
            top: nameTop,
            width: nameWidth,
            child: t < 0.35
                ? Opacity(
                    opacity: (1.0 - t * 3.0).clamp(0.0, 1.0),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Flexible(
                          child: Text(
                            room.name,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: nameSize, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                          ),
                        ),
                        IconButton(onPressed: onEditName, icon: const Icon(Icons.edit_outlined, size: 20, color: AppColors.primary), tooltip: 'Ubah nama grup'),
                      ],
                    ),
                  )
                : Text(
                    room.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: nameSize, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                  ),
          ),
          if (showExpandedDetails)
            Positioned(
              left: 20,
              right: 20,
              top: topPad + 220,
              child: IgnorePointer(
                ignoring: fade < 0.1,
                child: Opacity(
                  opacity: fade,
                  child: Column(
                    children: <Widget>[
                      Text(
                        'Grup \u00B7 $memberCount Anggota',
                        style: const TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w600),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                      _descriptionCard(),
                    ],
                  ),
                ),
              ),
            ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(height: 1, color: AppColors.border.withValues(alpha: 0.35 + 0.35 * t)),
          ),
        ],
      ),
    );
  }

  Widget _descriptionCard() {
    final bool empty = room.description.trim().isEmpty;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
      decoration: BoxDecoration(
        color: AppColors.field,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Text(
              empty ? 'Tambahkan deskripsi grup' : room.description,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: empty ? AppColors.textSecondary : AppColors.textPrimary, fontSize: 13, height: 1.35),
            ),
          ),
          IconButton(onPressed: onEditDescription, icon: const Icon(Icons.edit_outlined, size: 18, color: AppColors.primary), tooltip: 'Ubah deskripsi', visualDensity: VisualDensity.compact),
        ],
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _WhatsAppGroupHeaderDelegate oldDelegate) {
    return oldDelegate.room != room ||
        oldDelegate.memberCount != memberCount ||
        oldDelegate.minExtentHeight != minExtentHeight ||
        oldDelegate.maxExtentHeight != maxExtentHeight ||
        oldDelegate.topPad != topPad;
  }
}
