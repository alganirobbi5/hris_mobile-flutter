import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/api_config.dart';
import '../models/chat_room.dart';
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
  List<ChatContact> _members = const <ChatContact>[];
  List<ChatMessage> _messages = const <ChatMessage>[];
  bool _showAllMembers = false;
  final TextEditingController _memberSearch = TextEditingController();
  String _memberQuery = '';
  int? _storageBytes;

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
    try {
      final Map<String, dynamic> info = await RoomChatService.fetchGroupInfo(_room.id, client: widget.httpClient);
      if (mounted && info.isNotEmpty) {
        final ChatRoom p = ChatRoom.fromJson(info);
        setState(() {
          _room = ChatRoom(
            id: p.id.isNotEmpty ? p.id : _room.id,
            name: p.name.isNotEmpty ? p.name : _room.name,
            peerName: _room.peerName, peerRole: _room.peerRole, peerEmployeeId: _room.peerEmployeeId,
            lastMessage: _room.lastMessage, isGroup: true,
            description: p.description.isNotEmpty ? p.description : _room.description,
            memberCount: p.memberCount ?? _room.memberCount,
            isCreator: p.isCreator || _room.isCreator,
            avatarUrl: p.avatarUrl.isNotEmpty ? p.avatarUrl : _room.avatarUrl,
            creatorId: p.creatorId ?? _room.creatorId,
          );
        });
      }
    } catch (_) {}
    try {
      final List<ChatContact> members = await RoomChatService.fetchGroupMembers(_room.id, client: widget.httpClient);
      if (mounted) setState(() { _members = members; _loading = false; });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
    _loadMessages();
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
      if (!mounted) return;
      setState(() {
        _room = ChatRoom(
          id: _room.id, name: _room.name, peerName: _room.peerName, peerRole: _room.peerRole,
          peerEmployeeId: _room.peerEmployeeId, lastMessage: _room.lastMessage, isGroup: true,
          description: result, memberCount: _room.memberCount, isCreator: _room.isCreator,
          avatarUrl: _room.avatarUrl, creatorId: _room.creatorId,
        );
      });
      AppToast.success('Deskripsi grup diperbarui');
    } catch (e) {
      if (mounted) AppToast.error(e.toString());
    }
  }

  Future<void> _addUser() async {
    try {
      final List<ChatContact> contacts = await RoomChatService.fetchContacts(client: widget.httpClient);
      if (!mounted) return;
      final Set<int> existing = _members.map((ChatContact c) => c.userId).toSet();
      final List<ChatContact> available = contacts.where((ChatContact c) => !existing.contains(c.userId)).toList();
      final Set<int> selected = <int>{};
      final bool? ok = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        backgroundColor: AppColors.surface,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
        builder: (BuildContext context) => StatefulBuilder(
          builder: (BuildContext context, StateSetter setSheet) => SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const Text(' Anggota', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 12),
                  Flexible(
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: available.length,
                      itemBuilder: (BuildContext context, int index) {
                        final ChatContact c = available[index];
                        final bool aktif = selected.contains(c.userId);
                        return CheckboxListTile(
                          value: aktif,
                          title: Text(c.name.isNotEmpty ? c.name : c.username),
                          subtitle: Text(c.role),
                          onChanged: (bool? v) => setSheet(() {
                            if (v == true) { selected.add(c.userId); } else { selected.remove(c.userId); }
                          }),
                        );
                      },
                    ),
                  ),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: selected.isEmpty ? null : () => Navigator.pop(context, true),
                      child: Text('Tambah ()'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      if (ok != true || !mounted) return;
      await RoomChatService.addGroupMembers(_room.id, selected.toList(), client: widget.httpClient);
      if (!mounted) return;
      AppToast.success('Anggota ditambahkan');
      await _load();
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
      final Uint8List bytes = Uint8List.fromList(text.codeUnits);
      if (!mounted) return;
      await LampiranViewer.unduhBytes(
        context: context,
        bytes: bytes,
        fileName: fileName,
        mime: 'text/plain',
      );
      if (mounted) AppToast.success('Chat diekspor');
    } catch (e) {
      if (mounted) AppToast.error(e.toString());
    }
  }

  Future<void> _computeStorage() async {
    int bytes = 0;
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      for (final String k in prefs.getKeys()) {
        if (k.startsWith('room_chat_') || k.startsWith('group_sender_color_')) {
          final Object? v = prefs.get(k);
          if (v is String) bytes += v.length;
        }
      }
    } catch (_) {}
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
    if (mounted) setState(() => _storageBytes = bytes);
  }

  Future<void> _clearLocalMedia() async {
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('Hapus Media & File Lokal'),
        content: const Text('Ini hanya menghapus cache lokal di perangkat ini, tidak menghapus data di server.'),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Hapus')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      PaintingBinding.instance.imageCache.clear();
      PaintingBinding.instance.imageCache.clearLiveImages();
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final List<String> keys = prefs.getKeys().where((String k) => k.startsWith('room_chat_') || k.startsWith('group_sender_color_')).toList();
      for (final String k in keys) {
        await prefs.remove(k);
      }
      if (!mounted) return;
      setState(() => _storageBytes = 0);
      AppToast.success('Cache lokal dibersihkan');
    } catch (e) {
      if (mounted) AppToast.error(e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: CustomScrollView(
        slivers: <Widget>[
          SliverAppBar(
            pinned: true,
            expandedHeight: 270,
            backgroundColor: AppColors.surface,
            foregroundColor: AppColors.textPrimary,
            leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: _popResult),
            flexibleSpace: FlexibleSpaceBar(
              titlePadding: const EdgeInsets.only(left: 56, bottom: 16, right: 16),
              title: Text(
                _room.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w800, fontSize: 16),
              ),
              background: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 56, 20, 56),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Container(
                        width: 88, height: 88,
                        decoration: BoxDecoration(gradient: AppColors.primaryGradient, borderRadius: BorderRadius.circular(28)),
                        child: _room.avatarUrl.isNotEmpty
                            ? ClipRRect(borderRadius: BorderRadius.circular(28), child: Image.network(ApiConfig.secureWebUrl(_room.avatarUrl), fit: BoxFit.cover, errorBuilder: (_, _, _) => const Icon(Icons.groups_rounded, color: Colors.white, size: 44)))
                            : const Icon(Icons.groups_rounded, color: Colors.white, size: 44),
                      ),
                      const SizedBox(height: 12),
                      Text(_room.name, textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
                      const SizedBox(height: 4),
                      Text(' Anggota', style: const TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 8),
                      InkWell(
                        onTap: _editDescription,
                        borderRadius: BorderRadius.circular(10),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Flexible(
                                child: Text(
                                  _room.description.isEmpty ? 'Tambah deskripsi grup' : _room.description,
                                  maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center,
                                  style: TextStyle(color: _room.description.isEmpty ? AppColors.primary : AppColors.textSecondary, fontSize: 13),
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Icon(Icons.edit_outlined, size: 14, color: AppColors.primary),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(child: _buildTabs()),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            sliver: SliverToBoxAdapter(child: _buildTabContent()),
          ),
        ],
      ),
    );
  }

  Widget _buildTabs() {
    Widget tab(String label, _GroupTab t) {
      final bool active = _activeTab == t;
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: FilledButton.tonal(
            style: FilledButton.styleFrom(
              backgroundColor: active ? AppColors.primary.withValues(alpha: 0.14) : AppColors.field,
              foregroundColor: active ? AppColors.primary : AppColors.textSecondary,
            ),
            onPressed: () => setState(() => _activeTab = t),
            child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
        ),
      );
    }
    return Container(
      color: AppColors.surface,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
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
    if (_loading) return const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()));
    final List<ChatContact> filtered = _showAllMembers && _memberQuery.isNotEmpty
        ? _members.where((ChatContact c) {
            final String q = _memberQuery.toLowerCase();
            return c.name.toLowerCase().contains(q) || c.role.toLowerCase().contains(q) || c.username.toLowerCase().contains(q);
          }).toList()
        : _members;
    final List<ChatContact> visible = _showAllMembers ? filtered : filtered.take(5).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (_room.isCreator)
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
        for (final ChatContact c in visible) _memberTile(c),
        if (!_showAllMembers && _members.length > 5)
          TextButton(onPressed: () => setState(() => _showAllMembers = true), child: const Text('See All / Lihat Semua Anggota')),
        if (_showAllMembers && _members.length > 5)
          TextButton(onPressed: () => setState(() { _showAllMembers = false; _memberQuery = ''; _memberSearch.clear(); }), child: const Text('Tampilkan Lebih Sedikit')),
      ],
    );
  }

  Widget _memberTile(ChatContact c) {
    final bool isCreator = _room.creatorId != null && c.userId == _room.creatorId;
    return FutureBuilder<Color>(
      future: _memberColor(c),
      builder: (BuildContext context, AsyncSnapshot<Color> snap) {
        final Color color = snap.data ?? AppColors.primary;
        return ListTile(
          contentPadding: EdgeInsets.zero,
          leading: CircleAvatar(backgroundColor: color.withValues(alpha: 0.14), child: Text(_initials(c.name.isNotEmpty ? c.name : c.username), style: TextStyle(color: color, fontWeight: FontWeight.w800))),
          title: Text(c.name.isNotEmpty ? c.name : c.username, style: TextStyle(color: color, fontWeight: FontWeight.w700)),
          subtitle: Text(c.role.isNotEmpty ? c.role : '-'),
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
            label: Text(label),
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
        if (_mediaSub == _MediaSub.video) _fileList(videos, Icons.video_file_rounded),
        if (_mediaSub == _MediaSub.docs) _fileList(docs, Icons.insert_drive_file_rounded),
      ],
    );
  }

  Widget _linksList(List<String> links) {
    if (links.isEmpty) return const Padding(padding: EdgeInsets.all(20), child: Text('Belum ada link.', style: TextStyle(color: AppColors.textSecondary)));
    return Column(
      children: links.map((String raw) {
        final String href = raw.toLowerCase().startsWith('http') ? raw : 'https://';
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
    if (photos.isEmpty) return const Padding(padding: EdgeInsets.all(20), child: Text('Belum ada foto.', style: TextStyle(color: AppColors.textSecondary)));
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
            child: Image.network(ApiConfig.secureWebUrl(a.url), fit: BoxFit.cover, errorBuilder: (_, _, _) => Container(color: AppColors.field, child: const Icon(Icons.broken_image_outlined))),
          ),
        );
      },
    );
  }

  Widget _fileList(List<ChatMessage> items, IconData icon) {
    if (items.isEmpty) return const Padding(padding: EdgeInsets.all(20), child: Text('Belum ada file.', style: TextStyle(color: AppColors.textSecondary)));
    return Column(
      children: items.map((ChatMessage m) {
        final ChatAttachment a = m.attachment!;
        return ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(icon, color: AppColors.primary),
          title: Text(a.fileName, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(a.mime.isNotEmpty ? a.mime : 'File'),
          trailing: IconButton(
            icon: const Icon(Icons.open_in_new_rounded),
            onPressed: () => LampiranViewer.buka(context, sumber: a.url, namaFile: a.fileName, mime: a.mime),
          ),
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
          subtitle: _storageBytes == null ? 'Hitung penggunaan cache lokal' : 'Estimasi cache lokal: ',
          trailing: TextButton(onPressed: _computeStorage, child: const Text('Hitung')),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _clearLocalMedia,
              icon: const Icon(Icons.delete_sweep_outlined),
              label: const Text('Hapus Media & File Lokal'),
            ),
          ),
        ),
        _settingTile(
          icon: Icons.download_rounded,
          title: 'Export Chat',
          subtitle: 'Unduh riwayat chat grup sebagai .txt',
          onTap: _exportChat,
        ),
        _settingTile(
          icon: Icons.exit_to_app_rounded,
          title: 'Leave Grup',
          subtitle: 'Keluar dari grup ini',
          danger: true,
          onTap: _leaveGroup,
        ),
      ],
    );
  }

  Widget _settingTile({
    required IconData icon,
    required String title,
    required String subtitle,
    VoidCallback? onTap,
    Widget? trailing,
    bool danger = false,
  }) {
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
        trailing: trailing ?? (onTap != null ? const Icon(Icons.chevron_right_rounded) : null),
      ),
    );
  }
}





