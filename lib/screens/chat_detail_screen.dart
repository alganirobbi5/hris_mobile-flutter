import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../widgets/lampiran_preview.dart';
import 'main_screen.dart';

import '../models/chat_conversation.dart';
import '../models/lampiran_pengumuman.dart';
import '../models/chat_room.dart';
import '../config/api_config.dart';
import '../services/app_session.dart';
import '../services/employee_request.dart';
import '../services/hr_ticket_service.dart';
import '../services/room_chat_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_refresh_indicator.dart';
import '../widgets/app_toast.dart';
import '../widgets/glass_app_bar.dart';
import '../widgets/ticket_attachment_preview.dart';
import 'group_info_screen.dart';

typedef ChatMessageLoader = Future<List<ChatMessage>> Function(String roomId);
typedef ChatMessageSender = Future<ChatMessage> Function(
  String roomId,
  String message,
);
typedef ChatAttachmentSender = Future<ChatMessage> Function(
  String roomId,
  String message,
  List<HrTicketUpload> attachments,
);

class ChatDetailScreen extends StatefulWidget {
  const ChatDetailScreen({
    super.key,
    required this.room,
    this.httpClient,
    this.messageLoader,
    this.messageSender,
    this.attachmentSender,
    this.pollInterval = const Duration(seconds: 5),
  });

  final ChatRoom room;
  final http.Client? httpClient;
  final ChatMessageLoader? messageLoader;
  final ChatMessageSender? messageSender;
  final ChatAttachmentSender? attachmentSender;
  final Duration? pollInterval;

  @override
  State<ChatDetailScreen> createState() => _ChatDetailScreenState();
}

class _ChatDetailScreenState extends State<ChatDetailScreen>
    with WidgetsBindingObserver {
  static const Color _selectionBlue = Color(0xFF0284C7);
  static const List<Color> _senderPalette = <Color>[
    Color(0xFF0F766E),
    Color(0xFF4338CA),
    Color(0xFFEA580C),
    Color(0xFF7E22CE),
    Color(0xFF059669),
    Color(0xFF991B1B),
    Color(0xFF1D4ED8),
    Color(0xFF92400E),
    Color(0xFFBE185D),
    Color(0xFF0E7490),
    Color(0xFF4D7C0F),
    Color(0xFF6D28D9),
    Color(0xFFB45309),
    Color(0xFF0F766E),
  ];

  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _inputFocusNode = FocusNode();
  final Map<int, GlobalKey> _messageKeys = <int, GlobalKey>{};
  final Map<String, Color> _senderColors = <String, Color>{};
  List<ChatMessage> _messages = const <ChatMessage>[];
  List<PlatformFile> _attachments = const <PlatformFile>[];
  bool _isLoading = true;
  bool _isSending = false;
  Timer? _pollingTimer;
  bool _scrolledToBottom = false;
  ChatMessage? _selectedMessage;
  ChatMessage? _replyToMessage;
  int? _highlightedMessageId;
  bool _hasLeftGroup = false;
  DateTime? _leftGroupAt;
  late ChatRoom _room;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _room = widget.room;
    _loadSenderColors();
    _load();
    _refreshGroupInfo(silent: true);
    final Duration interval = widget.pollInterval ?? const Duration(seconds: 4);
    _pollingTimer = Timer.periodic(interval, (_) => _load(silent: true));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      _load(silent: true);
      _refreshGroupInfo(silent: true);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pollingTimer?.cancel();
    _scrollController.dispose();
    _inputFocusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _loadSenderColors() async {
    if (!_room.isGroup) return;
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final Set<String> keys = prefs.getKeys();
      final Map<String, Color> loaded = <String, Color>{};
      for (final String k in keys) {
        if (!k.startsWith('group_sender_color_')) continue;
        final int? v = prefs.getInt(k);
        if (v != null) {
          loaded[k.replaceFirst('group_sender_color_', '')] = Color(v);
        }
      }
      if (mounted) setState(() => _senderColors.addAll(loaded));
    } catch (_) {}
  }

  String _senderColorKey(ChatMessage message) {
    final int? sid = message.senderId;
    if (sid != null && sid > 0) return sid.toString();
    final String name = message.senderName.trim().toLowerCase();
    return name.isNotEmpty ? 'name:$name' : 'msg:${message.id}';
  }

  Future<Color> _colorForMessage(ChatMessage message) async {
    if (_isMine(message) || !_room.isGroup) return const Color(0xFF128C7E);
    final String key = _senderColorKey(message);
    final Color? cached = _senderColors[key];
    if (cached != null) return cached;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String prefKey = 'group_sender_color_$key';
    final int? stored = prefs.getInt(prefKey);
    if (stored != null) {
      final Color c = Color(stored);
      if (mounted) setState(() => _senderColors[key] = c);
      return c;
    }
    final Set<int> used = _senderColors.values
        .map((Color c) => c.toARGB32())
        .toSet();
    Color picked = _senderPalette[key.hashCode.abs() % _senderPalette.length];
    for (final Color c in _senderPalette) {
      if (!used.contains(c.toARGB32())) {
        picked = c;
        break;
      }
    }
    await prefs.setInt(prefKey, picked.toARGB32());
    if (mounted) setState(() => _senderColors[key] = picked);
    return picked;
  }

  void _ensureSenderColor(ChatMessage message) {
    if (_isMine(message) || !_room.isGroup) return;
    final String key = _senderColorKey(message);
    if (_senderColors.containsKey(key)) return;
    _colorForMessage(message);
  }

  Future<void> _refreshGroupInfo({bool silent = false}) async {
    if (!_room.isGroup) return;
    try {
      final Map<String, dynamic> info = await RoomChatService.fetchGroupInfo(
        _room.id,
        client: widget.httpClient,
      );
      if (!mounted || info.isEmpty) return;
      final ChatRoom latest = ChatRoom.fromJson(info);
      final ChatRoom merged = _room.copyWith(
        name: latest.name.trim().isNotEmpty ? latest.name : _room.name,
        description: latest.description.trim().isNotEmpty
            ? latest.description
            : _room.description,
        avatarUrl: latest.avatarUrl.trim().isNotEmpty
            ? latest.avatarUrl
            : _room.avatarUrl,
        memberCount: latest.memberCount ?? _room.memberCount,
        isCreator: latest.isCreator || _room.isCreator,
        creatorId: latest.creatorId ?? _room.creatorId,
      );
      final bool berubah =
          merged.name != _room.name ||
          merged.description != _room.description ||
          merged.avatarUrl != _room.avatarUrl ||
          merged.memberCount != _room.memberCount ||
          merged.isCreator != _room.isCreator ||
          merged.creatorId != _room.creatorId;
      if (!berubah) return;
      setState(() => _room = merged);
      await RoomChatService.saveConversation(
        ChatConversation.fromRoom(
          merged,
          lastMessageAt: DateTime.now(),
          unreadCount: 0,
        ),
      );
    } catch (_) {
      if (!silent && mounted) {
        AppToast.error('Gagal memuat info grup terbaru.');
      }
    }
  }

  Future<void> _load({bool silent = false}) async {
    if (!mounted) return;
    if (!silent) setState(() => _isLoading = true);
    try {
      final List<ChatMessage> messages = widget.messageLoader != null
          ? await widget.messageLoader!(_room.id)
          : await RoomChatService.fetchMessages(
              _room.id,
              client: widget.httpClient,
            );
      if (_room.isGroup) {
        await _refreshGroupInfo(silent: true);
      }
      if (!mounted) return;
      setState(() {
        final Set<int> serverIds = messages
            .where((ChatMessage m) => m.id > 0)
            .map((ChatMessage m) => m.id)
            .toSet();
        final List<ChatMessage> lokalBelumAda = _messages.where((
          ChatMessage m,
        ) {
          if (m.id == 0) return true;
          return !serverIds.contains(m.id);
        }).toList();
        List<ChatMessage> merged = <ChatMessage>[...messages, ...lokalBelumAda];
        if (_hasLeftGroup && _leftGroupAt != null) {
          merged = merged.where((ChatMessage m) {
            if (_isMine(m)) return true;
            final DateTime? dt = _messageDate(m);
            if (dt == null) return false;
            return !dt.isAfter(_leftGroupAt!);
          }).toList();
        }
        _messages = merged;
        _isLoading = false;
      });
      if (_messages.isNotEmpty) {
        if (!_scrolledToBottom) _scrolledToBottom = true;
        _scrollToBottom();
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _pickAttachments() async {
    final FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.any,
      withData: true,
    );
    if (!mounted || result == null) return;
    final List<PlatformFile> picked = result.files
        .where((PlatformFile file) => file.name.isNotEmpty)
        .toList();
    if (picked.isEmpty) return;
    setState(() {
      _attachments = <PlatformFile>[..._attachments, ...picked];
    });
  }

  Future<void> _send() async {
    if (_hasLeftGroup) return;
    final String text = _controller.text.trim();
    final bool adaLampiran = _attachments.isNotEmpty;
    if ((text.isEmpty && !adaLampiran) || _isSending) return;
    setState(() => _isSending = true);
    final ChatMessage? replyTo = _replyToMessage;
    try {
      late ChatMessage message;
      if (!adaLampiran) {
        message = widget.messageSender != null
            ? await widget.messageSender!(_room.id, text)
            : await RoomChatService.sendMessage(
                _room.id,
                text,
                replyToId: replyTo?.id,
                client: widget.httpClient,
              );
      } else {
        final List<HrTicketUpload> uploads = <HrTicketUpload>[];
        for (final PlatformFile file in _attachments) {
          uploads.add(await toTicketUpload(file));
        }
        message = widget.attachmentSender != null
            ? await widget.attachmentSender!(_room.id, text, uploads)
            : await RoomChatService.sendMessageWithAttachments(
                _room.id,
                text,
                uploads,
                replyToId: replyTo?.id,
                client: widget.httpClient,
              );
        if (message.attachment == null && uploads.isNotEmpty) {
          message = ChatMessage(
            id: message.id,
            message: message.message,
            senderName: message.senderName.isEmpty
                ? AppSession.username ?? ''
                : message.senderName,
            senderRole: message.senderRole,
            createdAt: message.createdAt,
            createdAtIso: message.createdAtIso,
            isReadByAll: message.isReadByAll,
            readCount: message.readCount,
            totalRecipients: message.totalRecipients,
            replyToId: message.replyToId ?? replyTo?.id,
            replyPreview: message.replyPreview ?? _replyPreviewFrom(replyTo),
            attachment: ChatAttachment(
              fileName: uploads.first.name,
              url: '',
              mime: uploads.first.mime,
            ),
          );
        }
      }
      if (replyTo != null &&
          message.replyToId == null &&
          message.replyPreview == null) {
        message = _withReply(message, replyTo);
      }
      if (!mounted) return;
      setState(() {
        _messages = <ChatMessage>[..._messages, message];
        _controller.clear();
        _attachments = const <PlatformFile>[];
        _replyToMessage = null;
        _isSending = false;
      });
      _scrollToBottom();

      await _updateConversationHistory(message, text);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isSending = false;
      });
      AppToast.error('Pesan gagal dikirim. Periksa koneksi lalu coba lagi.');
    }
  }

  Future<void> _updateConversationHistory(
    ChatMessage message,
    String text,
  ) async {
    try {
      final bool isMine = _isMine(message);
      final DateTime now = DateTime.now();

      final ChatRoom updatedRoom = ChatRoom(
        id: _room.id,
        name: _room.name,
        peerName: _room.peerName,
        peerRole: _room.peerRole,
        peerEmployeeId: _room.peerEmployeeId,
        lastMessage: text,
        isGroup: _room.isGroup,
        description: _room.description,
        memberCount: _room.memberCount,
        isCreator: _room.isCreator,
        avatarUrl: _room.avatarUrl,
        creatorId: _room.creatorId,
      );

      final ChatConversation conversation = ChatConversation.fromRoom(
        updatedRoom,
        lastMessageAt: now,
        unreadCount: isMine ? 0 : 1,
      );

      if (isMine) {
        await RoomChatService.saveConversation(conversation);
      } else {
        await RoomChatService.incrementUnread(_room.id);
        await RoomChatService.saveConversation(conversation);
      }
      if (mounted) setState(() {});
    } catch (_) {}
  }

  bool _isMine(ChatMessage message) {
    if (message.isMine == true) return true;
    if (message.id == -1) return true;
    final int? senderId = message.senderId;
    if (senderId != null) {
      final String sid = senderId.toString();
      final String? uid = AppSession.userId?.toString();
      final String? eid = AppSession.employeeId?.toString();
      if (uid != null && uid.isNotEmpty && sid == uid) return true;
      if (eid != null && eid.isNotEmpty && sid == eid) return true;
    }
    final String sender = message.senderName.trim().toLowerCase();
    if (sender.isEmpty) return false;
    return sender == (AppSession.username ?? '').trim().toLowerCase() ||
        sender == (AppSession.name ?? '').trim().toLowerCase();
  }

  DateTime? _messageDate(ChatMessage message) {
    final String iso = message.createdAtIso.trim().isNotEmpty
        ? message.createdAtIso
        : message.createdAt;
    if (iso.trim().isEmpty) return null;
    final String normalized = iso.trim();
    final bool hasOffset =
        normalized.endsWith('Z') ||
        normalized.endsWith('z') ||
        RegExp(r'[+-]\d{2}:?\d{2}$').hasMatch(normalized);
    try {
      final DateTime? parsed = DateTime.tryParse(normalized);
      if (parsed != null) {
        if (hasOffset) return parsed.toLocal();
        final DateTime? forcedUtc = DateTime.tryParse('${normalized}Z');
        return (forcedUtc ?? parsed).toLocal();
      }
    } catch (_) {}
    try {
      final String fallback = normalized.replaceFirst(' ', 'T');
      final bool fbOffset =
          fallback.endsWith('Z') ||
          fallback.endsWith('z') ||
          RegExp(r'[+-]\d{2}:?\d{2}$').hasMatch(fallback);
      final DateTime? parsed = DateTime.tryParse(fallback);
      if (parsed != null) {
        if (fbOffset) return parsed.toLocal();
        final DateTime? forcedUtc = DateTime.tryParse('${fallback}Z');
        return (forcedUtc ?? parsed).toLocal();
      }
    } catch (_) {}
    return null;
  }

  String _formatTime(ChatMessage message) {
    final DateTime? date = _messageDate(message);
    if (date == null) return '';
    return DateFormat('HH:mm', 'id_ID').format(date);
  }

  String? _dateSeparator(DateTime? date) {
    if (date == null) return null;
    final DateTime now = DateTime.now();
    final DateTime today = DateTime(now.year, now.month, now.day);
    final DateTime yesterday = today.subtract(const Duration(days: 1));
    final DateTime messageDate = DateTime(date.year, date.month, date.day);
    if (messageDate == today) return 'Hari Ini';
    if (messageDate == yesterday) return 'Kemarin';
    return DateFormat('dd MMM yyyy', 'id_ID').format(date);
  }

  String _senderLabel(ChatMessage message) =>
      _isMine(message) ? 'Anda' : message.senderName;

  String _previewText(ChatMessage message) {
    if (message.message.trim().isNotEmpty) return message.message.trim();
    if (message.attachment != null) {
      return message.attachment!.fileName.isNotEmpty
          ? message.attachment!.fileName
          : 'Lampiran';
    }
    return 'Pesan';
  }

  ChatReplyPreview? _replyPreviewFrom(ChatMessage? message) {
    if (message == null) return null;
    return ChatReplyPreview(
      id: message.id,
      senderName: _senderLabel(message),
      message: message.message,
      attachmentName: message.attachment?.fileName ?? '',
    );
  }

  ChatMessage _withReply(ChatMessage message, ChatMessage replyTo) {
    return ChatMessage(
      id: message.id,
      message: message.message,
      senderName: message.senderName,
      senderRole: message.senderRole,
      createdAt: message.createdAt,
      createdAtIso: message.createdAtIso,
      attachment: message.attachment,
      isReadByAll: message.isReadByAll,
      readCount: message.readCount,
      totalRecipients: message.totalRecipients,
      replyToId: replyTo.id,
      replyPreview: _replyPreviewFrom(replyTo),
    );
  }

  void _enterSelection(ChatMessage message) {
    setState(() => _selectedMessage = message);
  }

  void _exitSelection() {
    setState(() => _selectedMessage = null);
  }

  void _startReply() {
    final ChatMessage? selected = _selectedMessage;
    if (selected == null) return;
    setState(() {
      _replyToMessage = selected;
      _selectedMessage = null;
    });
  }

  void _startReplyFor(ChatMessage message) {
    setState(() {
      _replyToMessage = message;
      _selectedMessage = null;
    });
  }

  Future<void> _forwardMessageDirect(ChatMessage message) async {
    _selectedMessage = message;
    await _forwardSelected();
  }

  Future<void> _scrollToMessage(int messageId) async {
    final GlobalKey? key = _messageKeys[messageId];
    final BuildContext? ctx = key?.currentContext;
    if (ctx != null) {
      await Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
        alignment: 0.3,
      );
      if (!mounted) return;
      setState(() => _highlightedMessageId = messageId);
      Future<void>.delayed(const Duration(milliseconds: 900), () {
        if (mounted && _highlightedMessageId == messageId) {
          setState(() => _highlightedMessageId = null);
        }
      });
    }
  }

  Future<void> _copySelected() async {
    final ChatMessage? selected = _selectedMessage;
    if (selected == null) return;
    final String text = _previewText(selected);
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    _exitSelection();
    AppToast.success('Pesan disalin');
  }

  Future<void> _confirmDeleteSelected() async {
    final ChatMessage? selected = _selectedMessage;
    if (selected == null || !_isMine(selected)) return;
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('Hapus pesan'),
        content: const Text('Hapus pesan ini?'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await RoomChatService.deleteMessage(
        _room.id,
        selected.id,
        client: widget.httpClient,
      );
      if (!mounted) return;
      setState(() {
        _messages = _messages
            .where((ChatMessage m) => m.id != selected.id)
            .toList();
        _selectedMessage = null;
      });
    } catch (e) {
      if (!mounted) return;
      AppToast.error(e.toString());
    }
  }

  Future<void> _showMessageInfo() async {
    final ChatMessage? selected = _selectedMessage;
    if (selected == null) return;
    final ChatMessage msg = selected;
    _exitSelection();
    try {
      final ChatMessageInfo info = await RoomChatService.fetchMessageInfo(
        _room.id,
        msg.id,
        client: widget.httpClient,
      );
      if (!mounted) return;
      final int readCount = info.readCount > 0
          ? info.readCount
          : info.readers.length;
      final int total = info.totalRecipients;
      final String ringkasan = _room.isGroup
          ? 'Dibaca oleh $readCount${total > 0 ? ' dari $total' : ''} karyawan'
          : (readCount >= 1 ? 'Dibaca' : 'Terkirim');
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: AppColors.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (BuildContext context) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text(
                  'Info Pesan',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.field,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(_previewText(info.message)),
                ),
                const SizedBox(height: 10),
                Text(
                  'Waktu kirim: ${_formatTime(info.message)}',
                  style: const TextStyle(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 4),
                Text(
                  ringkasan,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                if (info.readers.isEmpty)
                  const Text(
                    'Belum ada data pembaca.',
                    style: TextStyle(color: AppColors.textSecondary),
                  )
                else
                  Flexible(
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: info.readers.length,
                      itemBuilder: (BuildContext context, int index) {
                        final ChatMessageReader r = info.readers[index];
                        String jam = r.readAt;
                        try {
                          final DateTime? parsed = DateTime.tryParse(r.readAt);
                          if (parsed != null) {
                            jam = DateFormat(
                              'HH:mm',
                              'id_ID',
                            ).format(parsed.toLocal());
                          }
                        } catch (_) {}
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(r.name),
                          subtitle: Text(r.role.isEmpty ? '-' : r.role),
                          trailing: Text(
                            jam,
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      AppToast.error(e.toString());
    }
  }

  Future<void> _forwardSelected() async {
    final ChatMessage? selected = _selectedMessage;
    if (selected == null) return;
    final ChatMessage msg = selected;
    _exitSelection();
    try {
      final List<ChatRoom> rooms = widget.httpClient == null
          ? await RoomChatService.fetchRooms()
          : await RoomChatService.fetchRooms(client: widget.httpClient);
      final List<ChatContact> contacts = widget.httpClient == null
          ? await RoomChatService.fetchContacts()
          : await RoomChatService.fetchContacts(client: widget.httpClient);
      if (!mounted) return;

      final List<ChatRoom> groupTargets = <ChatRoom>[];
      final List<_ForwardTarget> personalTargets = <_ForwardTarget>[];
      final Set<String> seen = <String>{};
      final Set<int> seenUsers = <int>{};

      for (final ChatRoom r in rooms) {
        if (r.id == _room.id) continue;
        final String name = r.isGroup
            ? r.name
            : (r.peerName.isNotEmpty ? r.peerName : r.name);
        final String key = r.isGroup
            ? 'g:${r.id}'
            : 'u:${r.peerEmployeeId ?? name}';
        if (!seen.add(key)) continue;
        if (r.isGroup) {
          groupTargets.add(r);
        } else {
          final int? uid = r.peerEmployeeId;
          if (uid != null) seenUsers.add(uid);
          personalTargets.add(
            _ForwardTarget(
              roomId: r.id,
              name: name,
              subtitle: r.peerRole,
              isGroup: false,
              userId: uid,
            ),
          );
        }
      }
      for (final ChatContact c in contacts) {
        if (seenUsers.contains(c.userId)) continue;
        seenUsers.add(c.userId);
        personalTargets.add(
          _ForwardTarget(
            roomId: '',
            name: c.name.isNotEmpty ? c.name : c.username,
            subtitle: c.role.isNotEmpty
                ? c.role
                : (c.username.isNotEmpty ? '@${c.username}' : 'Kontak'),
            isGroup: false,
            userId: c.userId,
          ),
        );
      }

      if (groupTargets.isEmpty && personalTargets.isEmpty) {
        AppToast.error('Tidak ada tujuan penerusan.');
        return;
      }

      final Set<String> selectedGroupIds = <String>{};
      final Set<String> selectedPersonalKeys = <String>{};
      String query = '';
      final bool? sent = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        backgroundColor: AppColors.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (BuildContext context) => StatefulBuilder(
          builder: (BuildContext context, StateSetter setSheet) {
            final String q = query.trim().toLowerCase();
            final List<ChatRoom> filteredGroups = groupTargets
                .where(
                  (ChatRoom r) => q.isEmpty || r.name.toLowerCase().contains(q),
                )
                .toList();
            final List<_ForwardTarget> filteredPersonal = personalTargets
                .where(
                  (_ForwardTarget t) =>
                      q.isEmpty ||
                      t.name.toLowerCase().contains(q) ||
                      t.subtitle.toLowerCase().contains(q),
                )
                .toList();
            final int totalSelected =
                selectedGroupIds.length + selectedPersonalKeys.length;
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  16,
                  20,
                  20 + MediaQuery.of(context).viewInsets.bottom,
                ),
                child: SizedBox(
                  height: MediaQuery.of(context).size.height * 0.72,
                  child: Column(
                    children: <Widget>[
                      const Text(
                        'Teruskan Pesan',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        decoration: const InputDecoration(
                          hintText: 'Cari grup atau kontak...',
                          prefixIcon: Icon(Icons.search),
                          isDense: true,
                        ),
                        onChanged: (String v) => setSheet(() => query = v),
                      ),
                      const SizedBox(height: 8),
                      Expanded(
                        child: ListView(
                          children: <Widget>[
                            if (filteredGroups.isNotEmpty) ...<Widget>[
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 6),
                                child: Text(
                                  'Grup',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ),
                              for (final ChatRoom r in filteredGroups)
                                CheckboxListTile(
                                  value: selectedGroupIds.contains(r.id),
                                  title: Text(r.name),
                                  subtitle: const Text(
                                    'Ruang Obrolan Karyawan',
                                  ),
                                  onChanged: (bool? v) => setSheet(() {
                                    if (v == true) {
                                      selectedGroupIds.add(r.id);
                                    } else {
                                      selectedGroupIds.remove(r.id);
                                    }
                                  }),
                                ),
                            ],
                            if (filteredPersonal.isNotEmpty) ...<Widget>[
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 6),
                                child: Text(
                                  'Obrolan & Kontak',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ),
                              for (final _ForwardTarget t in filteredPersonal)
                                CheckboxListTile(
                                  value: selectedPersonalKeys.contains(t.key),
                                  title: Text(t.name),
                                  subtitle: Text(t.subtitle),
                                  onChanged: (bool? v) => setSheet(() {
                                    if (v == true) {
                                      selectedPersonalKeys.add(t.key);
                                    } else {
                                      selectedPersonalKeys.remove(t.key);
                                    }
                                  }),
                                ),
                            ],
                            if (filteredGroups.isEmpty &&
                                filteredPersonal.isEmpty)
                              const Padding(
                                padding: EdgeInsets.all(16),
                                child: Text(
                                  'Tidak ada hasil.',
                                  style: TextStyle(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: totalSelected == 0
                              ? null
                              : () => Navigator.pop(context, true),
                          child: Text('Kirim ($totalSelected)'),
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
      if (sent != true || !mounted) return;

      final Set<String> targetRoomIds = <String>{...selectedGroupIds};
      for (final _ForwardTarget t in personalTargets) {
        if (!selectedPersonalKeys.contains(t.key)) continue;
        if (t.roomId.isNotEmpty) {
          targetRoomIds.add(t.roomId);
        } else if (t.userId != null) {
          final ChatRoom dm = await RoomChatService.openDirectRoom(
            t.userId!,
            client: widget.httpClient,
          );
          targetRoomIds.add(dm.id);
        }
      }
      if (targetRoomIds.isEmpty) {
        AppToast.error('Tidak ada tujuan penerusan.');
        return;
      }
      await RoomChatService.forwardMessage(
        _room.id,
        msg.id,
        targetRoomIds.toList(),
        client: widget.httpClient,
      );
      if (!mounted) return;
      AppToast.success('Pesan diteruskan');
    } catch (e) {
      if (!mounted) return;
      AppToast.error(e.toString());
    }
  }

  Future<void> _openGroupInfo() async {
    if (!_room.isGroup) return;
    final GroupInfoResult? result = await Navigator.of(context)
        .push<GroupInfoResult>(
          MaterialPageRoute<GroupInfoResult>(
            builder: (_) =>
                GroupInfoScreen(room: _room, httpClient: widget.httpClient),
          ),
        );
    if (!mounted) return;
    if (result != null) {
      setState(() {
        if (result.room != null) _room = result.room!;
        if (result.leftGroup) {
          _hasLeftGroup = true;
          _leftGroupAt = DateTime.now();
        }
      });
    }
    await _refreshGroupInfo(silent: true);
  }

  @override
  Widget build(BuildContext context) {
    final String title = _room.isGroup
        ? _room.name
        : (_room.peerName.isEmpty ? _room.name : _room.peerName);
    final bool selecting = _selectedMessage != null;
    return Scaffold(
      backgroundColor: const Color(0xFFEFEAE2),
      appBar: selecting
          ? AppBar(
              backgroundColor: AppColors.surface,
              foregroundColor: AppColors.textPrimary,
              elevation: 0.5,
              leading: IconButton(
                icon: const Icon(Icons.close),
                onPressed: _exitSelection,
              ),
              title: const Text('1'),
              actions: <Widget>[
                IconButton(
                  tooltip: 'Balas',
                  icon: const Icon(Icons.reply),
                  onPressed: _startReply,
                ),
                IconButton(
                  tooltip: 'Info',
                  icon: const Icon(Icons.info_outline),
                  onPressed: _showMessageInfo,
                ),
                if (_isMine(_selectedMessage!))
                  IconButton(
                    tooltip: 'Hapus',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: _confirmDeleteSelected,
                  ),
                IconButton(
                  tooltip: 'Teruskan',
                  icon: const Icon(Icons.shortcut),
                  onPressed: _forwardSelected,
                ),
                PopupMenuButton<String>(
                  tooltip: 'Menu',
                  icon: const Icon(Icons.more_vert),
                  onSelected: (String value) {
                    if (value == 'copy') _copySelected();
                  },
                  itemBuilder: (BuildContext context) =>
                      const <PopupMenuEntry<String>>[
                        PopupMenuItem<String>(
                          value: 'copy',
                          child: ListTile(
                            leading: Icon(Icons.copy),
                            title: Text('Salin'),
                            contentPadding: EdgeInsets.zero,
                            dense: true,
                          ),
                        ),
                      ],
                ),
              ],
            )
          : GlassAppBar(
              leading: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  IconButton(
                    tooltip: 'Keluar',
                    icon: const Icon(Icons.arrow_back_rounded),
                    onPressed: () {
                      if (Navigator.of(context).canPop()) {
                        Navigator.of(context).pop();
                      } else {
                        Navigator.of(context).pushAndRemoveUntil(
                          MaterialPageRoute<void>(
                            builder: (_) => const MainScreen(initialIndex: 3),
                          ),
                          (Route<dynamic> _) => false,
                        );
                      }
                    },
                  ),
                  Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: _GroupAvatar(room: _room, size: 34),
                  ),
                ],
              ),
              title: InkWell(
                onTap: _room.isGroup ? _openGroupInfo : null,
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Flexible(
                            child: Text(
                              title,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: AppColors.success,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2),
                            ),
                          ),
                        ],
                      ),
                      Text(
                        _room.isGroup
                            ? (_room.description.trim().isNotEmpty
                                  ? _room.description
                                  : 'Ketuk untuk info grup')
                            : _room.peerRole,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              showBackButton: false,
            ),
      body: SafeArea(
        top: false,
        child: Column(
          children: <Widget>[
            Expanded(
              child: AppRefreshIndicator(
                onRefresh: () => _load(),
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : ListView.builder(
                        controller: _scrollController,
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                        itemCount: _chatItems.length,
                        itemBuilder: (BuildContext context, int index) {
                          return _chatItems[index];
                        },
                      ),
              ),
            ),
            if (_hasLeftGroup)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
                color: AppColors.surface,
                child: const Text(
                  'Anda telah keluar dari grup ini',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              )
            else
              _buildInputArea(),
          ],
        ),
      ),
    );
  }

  List<Widget> get _chatItems {
    final List<Widget> items = <Widget>[];
    String? lastSeparator;
    for (final ChatMessage message in _messages) {
      _ensureSenderColor(message);
      final DateTime? messageTime = _messageDate(message);
      final String? separator = _dateSeparator(messageTime);
      if (separator != null && separator != lastSeparator) {
        items.add(_buildDateSeparatorWidget(separator));
        lastSeparator = separator;
      }
      final GlobalKey key = _messageKeys.putIfAbsent(
        message.id > 0 ? message.id : message.hashCode,
        () => GlobalKey(),
      );
      final int msgKeyId = message.id > 0 ? message.id : message.hashCode;
      final bool mine = _isMine(message);
      final Color senderColor = mine
          ? Theme.of(context).colorScheme.primary
          : (_senderColors[_senderColorKey(message)] ??
                const Color(0xFF128C7E));
      items.add(
        KeyedSubtree(
          key: key,
          child: _SwipeActionBubble(
            mine: mine,
            onReply: () => _startReplyFor(message),
            onForward: () => _forwardMessageDirect(message),
            child: _ChatBubble(
              message: message,
              mine: mine,
              time: _formatTime(message),
              isGroup: _room.isGroup,
              selected: _selectedMessage?.id == message.id && message.id != 0,
              highlighted: _highlightedMessageId == msgKeyId,
              senderColor: senderColor,
              onLongPress: () => _enterSelection(message),
              onTap: () {
                if (_selectedMessage != null) {
                  _exitSelection();
                }
              },
              onReplyTap: (int id) => _scrollToMessage(id),
            ),
          ),
        ),
      );
    }
    return items;
  }

  Widget _buildDateSeparatorWidget(String date) {
    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 10),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.9),
          borderRadius: BorderRadius.circular(10),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 3,
            ),
          ],
        ),
        child: Text(
          date,
          style: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: AppColors.textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildInputArea() {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (_replyToMessage != null) ...<Widget>[
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.field,
                borderRadius: BorderRadius.circular(12),
                border: const Border(
                  left: BorderSide(color: _selectionBlue, width: 4),
                ),
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          _senderLabel(_replyToMessage!),
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: _selectionBlue,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _previewText(_replyToMessage!),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () => setState(() => _replyToMessage = null),
                    tooltip: 'Batalkan balasan',
                  ),
                ],
              ),
            ),
          ],
          if (_attachments.isNotEmpty) ...<Widget>[
            for (int i = 0; i < _attachments.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: TicketAttachmentPreview(
                  file: _attachments[i],
                  onRemove: () => setState(
                    () => _attachments = _attachments
                        .asMap()
                        .entries
                        .where((MapEntry<int, PlatformFile> e) => e.key != i)
                        .map((MapEntry<int, PlatformFile> e) => e.value)
                        .toList(),
                  ),
                ),
              ),
            const SizedBox(height: 6),
          ],
          Row(
            children: <Widget>[
              IconButton(
                tooltip: 'Lampirkan File',
                onPressed: _isSending ? null : _pickAttachments,
                icon: const Icon(Icons.attach_file),
                color: AppColors.textSecondary,
              ),
              Expanded(
                child: Focus(
                  onKeyEvent: (FocusNode node, KeyEvent event) {
                    if (event is KeyDownEvent &&
                        event.logicalKey == LogicalKeyboardKey.enter) {
                      if (HardwareKeyboard.instance.isShiftPressed) {
                        final TextEditingValue v = _controller.value;
                        final int start = v.selection.start < 0
                            ? v.text.length
                            : v.selection.start;
                        final int end = v.selection.end < 0
                            ? v.text.length
                            : v.selection.end;
                        final String next = v.text.replaceRange(
                          start,
                          end,
                          '\n',
                        );
                        _controller.value = v.copyWith(
                          text: next,
                          selection: TextSelection.collapsed(offset: start + 1),
                        );
                        return KeyEventResult.handled;
                      }
                      _send();
                      return KeyEventResult.handled;
                    }
                    return KeyEventResult.ignored;
                  },
                  child: TextField(
                    controller: _controller,
                    focusNode: _inputFocusNode,
                    minLines: 1,
                    maxLines: 5,
                    keyboardType: TextInputType.multiline,
                    textInputAction: TextInputAction.newline,
                    decoration: InputDecoration(
                      hintText: 'Ketik pesan...',
                      filled: true,
                      fillColor: AppColors.field,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                tooltip: 'Kirim pesan',
                onPressed: _isSending ? null : _send,
                icon: const Icon(Icons.send_rounded),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GroupAvatar extends StatelessWidget {
  const _GroupAvatar({required this.room, this.size = 34});

  final ChatRoom room;
  final double size;

  String get _initials {
    final String nama = room.isGroup
        ? room.name
        : (room.peerName.isEmpty ? room.name : room.peerName);
    if (nama.isEmpty) return '?';
    return nama
        .split(RegExp(r'\s+'))
        .where((String part) => part.isNotEmpty)
        .take(2)
        .map((String part) => part[0].toUpperCase())
        .join();
  }

  @override
  Widget build(BuildContext context) {
    final String resolvedAvatar = ApiConfig.resolveFileUrl(room.avatarUrl);
    final Widget fallback = Center(
      child: room.isGroup
          ? Icon(Icons.groups_rounded, color: Colors.white, size: size * 0.55)
          : Text(
              _initials,
              style: TextStyle(
                fontSize: size * 0.55,
                fontWeight: FontWeight.w800,
                color: AppColors.primary,
              ),
            ),
    );
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: room.isGroup ? AppColors.primaryGradient : null,
        color: room.isGroup ? null : AppColors.primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: resolvedAvatar.isNotEmpty
          ? Image.network(
              resolvedAvatar,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => fallback,
            )
          : fallback,
    );
  }
}

class _ChatBubble extends StatelessWidget {
  const _ChatBubble({
    required this.message,
    required this.mine,
    required this.time,
    required this.isGroup,
    required this.senderColor,
    this.selected = false,
    this.highlighted = false,
    this.onLongPress,
    this.onTap,
    this.onReplyTap,
  });

  final ChatMessage message;
  final bool mine;
  final String time;
  final bool isGroup;
  final Color senderColor;
  final bool selected;
  final bool highlighted;
  final VoidCallback? onLongPress;
  final VoidCallback? onTap;
  final ValueChanged<int>? onReplyTap;

  static const Color _checkBlue = Color(0xFF0284C7);

  @override
  Widget build(BuildContext context) {
    final double maxW = MediaQuery.of(context).size.width * 0.75;
    final Color bubbleColor = mine
        ? Theme.of(context).colorScheme.primary
        : Colors.white;
    final Color textColor = mine ? Colors.white : AppColors.textPrimary;
    final Color timeColor = mine
        ? Colors.white.withValues(alpha: 0.88)
        : AppColors.textSecondary.withValues(alpha: 0.85);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Align(
        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxW),
          child: GestureDetector(
            onLongPress: onLongPress,
            onTap: onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
              decoration: BoxDecoration(
                color: highlighted ? const Color(0xFFFFF59D) : bubbleColor,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(14),
                  topRight: const Radius.circular(14),
                  bottomLeft: mine ? const Radius.circular(14) : Radius.zero,
                  bottomRight: mine ? Radius.zero : const Radius.circular(14),
                ),
                border: selected
                    ? Border.all(color: _checkBlue, width: 1.2)
                    : null,
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: Colors.black.withValues(
                      alpha: selected ? 0.08 : 0.05,
                    ),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ],
              ),
              foregroundDecoration: selected
                  ? BoxDecoration(
                      color: _checkBlue.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.only(
                        topLeft: const Radius.circular(14),
                        topRight: const Radius.circular(14),
                        bottomLeft: mine
                            ? const Radius.circular(14)
                            : Radius.zero,
                        bottomRight: mine
                            ? Radius.zero
                            : const Radius.circular(14),
                      ),
                    )
                  : null,
              child: Column(
                crossAxisAlignment: mine
                    ? CrossAxisAlignment.end
                    : CrossAxisAlignment.start,
                children: <Widget>[
                  if (!mine && message.senderName.isNotEmpty && isGroup)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: Text(
                        message.senderName,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: senderColor,
                        ),
                      ),
                    ),
                  if (message.replyPreview != null || message.replyToId != null)
                    _replyQuote(context),
                  if (message.message.isNotEmpty)
                    _LinkedText(
                      text: message.message,
                      style: TextStyle(
                        fontSize: 14.5,
                        color: textColor,
                        height: 1.35,
                      ),
                      linkStyle: TextStyle(
                        fontSize: 14.5,
                        color: mine ? Colors.white : AppColors.primary,
                        height: 1.35,
                        decoration: TextDecoration.underline,
                        decorationColor: mine
                            ? Colors.white
                            : AppColors.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  if (message.attachment != null) ...<Widget>[
                    const SizedBox(height: 6),
                    _attachmentCard(context, message.attachment!, mine: mine),
                  ],
                  const SizedBox(height: 2),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: <Widget>[
                      Text(
                        time,
                        style: TextStyle(fontSize: 10.5, color: timeColor),
                      ),
                      if (mine) ...<Widget>[
                        const SizedBox(width: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 3,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.92),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(
                            message.isReadByAll ? Icons.done_all : Icons.done,
                            size: 14,
                            color: _checkBlue,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _replyQuote(BuildContext context) {
    final ChatReplyPreview? preview = message.replyPreview;
    final String name = preview?.senderName.isNotEmpty == true
        ? preview!.senderName
        : 'Pesan';
    final String text = preview?.previewText ?? 'Pesan';
    final Color bg = mine
        ? Colors.white.withValues(alpha: 0.16)
        : Colors.black.withValues(alpha: 0.04);
    final Color nameColor = mine ? Colors.white : _checkBlue;
    final Color textColor = mine
        ? Colors.white.withValues(alpha: 0.9)
        : AppColors.textSecondary;
    return GestureDetector(
      onTap: message.replyToId != null
          ? () => onReplyTap?.call(message.replyToId!)
          : null,
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(8),
          border: Border(
            left: BorderSide(
              color: mine ? Colors.white70 : _checkBlue,
              width: 3,
            ),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: nameColor,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: textColor),
            ),
          ],
        ),
      ),
    );
  }

  Widget _attachmentCard(
    BuildContext context,
    ChatAttachment attachment, {
    required bool mine,
  }) {
    final String mime = attachment.mime.isNotEmpty
        ? attachment.mime
        : HrTicketService.mimeFromExtension(
            attachment.fileName.split('.').last.toLowerCase(),
          );
    final bool isImage = mime.startsWith('image/');
    final bool isVideo = mime.startsWith('video/');
    final bool bisaDibuka = attachment.url.trim().isNotEmpty;
    final String resolvedUrl = EmployeeRequest.resolveServerFileUrl(
      attachment.url,
    );
    if ((isImage || isVideo) && resolvedUrl.isNotEmpty) {
      return ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 220),
        child: LampiranPreview(
          lampiran: LampiranPengumuman(
            url: attachment.url,
            namaFile: attachment.fileName,
            mime: mime,
          ),
          compact: true,
          height: 160,
          allowPlayback: true,
          allowOpen: true,
        ),
      );
    }
    return _fileCard(context, attachment, bisaDibuka, mine: mine);
  }

  Widget _fileCard(
    BuildContext context,
    ChatAttachment attachment,
    bool bisaDibuka, {
    required bool mine,
  }) {
    final String mime = attachment.mime.isNotEmpty
        ? attachment.mime
        : HrTicketService.mimeFromExtension(
            attachment.fileName.split('.').last.toLowerCase(),
          );
    final bool isVideo = mime.startsWith('video/');
    final bool isImage = mime.startsWith('image/');
    final Color fg = mine ? Colors.white : AppColors.textPrimary;
    final Color sub = mine
        ? Colors.white.withValues(alpha: 0.85)
        : AppColors.textSecondary;
    return InkWell(
      onTap: bisaDibuka ? () => _openAttachment(context, attachment) : null,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: mine
              ? Colors.white.withValues(alpha: 0.16)
              : Colors.white.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: mine ? Colors.white24 : AppColors.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              isVideo
                  ? Icons.video_file_rounded
                  : isImage
                  ? Icons.image_outlined
                  : Icons.insert_drive_file_rounded,
              color: mine ? Colors.white : AppColors.primary,
              size: 30,
            ),
            const SizedBox(width: 10),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 170),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    attachment.fileName,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: fg,
                    ),
                  ),
                  Text(
                    isVideo
                        ? 'Video'
                        : isImage
                        ? 'Foto'
                        : 'Dokumen',
                    style: TextStyle(fontSize: 10.5, color: sub),
                  ),
                ],
              ),
            ),
            if (bisaDibuka)
              Padding(
                padding: const EdgeInsets.only(left: 6),
                child: Icon(
                  Icons.open_in_new_rounded,
                  size: 16,
                  color: mine ? Colors.white : AppColors.primary,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _openAttachment(
    BuildContext context,
    ChatAttachment attachment,
  ) => LampiranViewer.buka(
    context,
    sumber: attachment.url,
    namaFile: attachment.fileName,
    mime: attachment.mime,
  );
}

class _ForwardTarget {
  const _ForwardTarget({
    required this.roomId,
    required this.name,
    required this.subtitle,
    required this.isGroup,
    this.userId,
  });

  final String roomId;
  final String name;
  final String subtitle;
  final bool isGroup;
  final int? userId;

  String get key => isGroup ? 'g:$roomId' : 'u:${userId ?? roomId}';
}

class _SwipeActionBubble extends StatefulWidget {
  const _SwipeActionBubble({
    required this.mine,
    required this.onReply,
    required this.onForward,
    required this.child,
  });

  final bool mine;
  final VoidCallback onReply;
  final VoidCallback onForward;
  final Widget child;

  @override
  State<_SwipeActionBubble> createState() => _SwipeActionBubbleState();
}

class _SwipeActionBubbleState extends State<_SwipeActionBubble> {
  static const double _threshold = 56;
  double _dragDx = 0;
  bool _triggered = false;

  void _onUpdate(DragUpdateDetails d) {
    final double next = (_dragDx + d.delta.dx).clamp(-90.0, 90.0);
    if (!_triggered && next.abs() >= _threshold) {
      _triggered = true;
      if (!kIsWeb) HapticFeedback.lightImpact();
    }
    if (_triggered && next.abs() < _threshold) _triggered = false;
    setState(() => _dragDx = next);
  }

  void _onEnd(DragEndDetails _) {
    final double dx = _dragDx;
    setState(() {
      _dragDx = 0;
      _triggered = false;
    });
    if (dx.abs() < _threshold) return;
    if (widget.mine) {
      if (dx < 0) {
        widget.onReply();
      } else {
        widget.onForward();
      }
    } else {
      if (dx > 0) {
        widget.onReply();
      } else {
        widget.onForward();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool showReply = widget.mine ? _dragDx < -8 : _dragDx > 8;
    final Alignment iconAlign = showReply
        ? (widget.mine ? Alignment.centerRight : Alignment.centerLeft)
        : (widget.mine ? Alignment.centerLeft : Alignment.centerRight);
    return Stack(
      alignment: Alignment.center,
      children: <Widget>[
        if (_dragDx.abs() > 8)
          Align(
            alignment: iconAlign,
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 10),
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(
                showReply ? Icons.reply_rounded : Icons.shortcut_rounded,
                size: 18,
                color: AppColors.primary,
              ),
            ),
          ),
        Transform.translate(
          offset: Offset(_dragDx, 0),
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onHorizontalDragUpdate: _onUpdate,
            onHorizontalDragEnd: _onEnd,
            child: widget.child,
          ),
        ),
      ],
    );
  }
}

class _LinkedText extends StatelessWidget {
  const _LinkedText({
    required this.text,
    required this.style,
    required this.linkStyle,
  });

  final String text;
  final TextStyle style;
  final TextStyle linkStyle;

  static final RegExp _urlRegex = RegExp(
    r'((?:https?:\/\/|www\.)[^\s]+)',
    caseSensitive: false,
  );

  @override
  Widget build(BuildContext context) {
    final List<InlineSpan> spans = <InlineSpan>[];
    int start = 0;
    for (final RegExpMatch m in _urlRegex.allMatches(text)) {
      if (m.start > start) {
        spans.add(TextSpan(text: text.substring(start, m.start), style: style));
      }
      final String raw = m.group(0)!;
      final String href = raw.toLowerCase().startsWith('http')
          ? raw
          : 'https://';
      spans.add(
        TextSpan(
          text: raw,
          style: linkStyle,
          recognizer: TapGestureRecognizer()
            ..onTap = () async {
              final Uri? uri = Uri.tryParse(href);
              if (uri == null) return;
              await launchUrl(uri, mode: LaunchMode.externalApplication);
            },
        ),
      );
      start = m.end;
    }
    if (start < text.length) {
      spans.add(TextSpan(text: text.substring(start), style: style));
    }
    if (spans.isEmpty) return Text(text, style: style);
    return RichText(text: TextSpan(children: spans));
  }
}
