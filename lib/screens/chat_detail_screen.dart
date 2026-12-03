import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import '../models/chat_conversation.dart';
import '../models/chat_room.dart';
import '../services/app_session.dart';
import '../services/hr_ticket_service.dart';
import '../services/room_chat_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_refresh_indicator.dart';
import '../widgets/app_toast.dart';
import '../widgets/glass_app_bar.dart';
import '../widgets/ticket_attachment_preview.dart';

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

class _ChatDetailScreenState extends State<ChatDetailScreen> {
  static const Color _selectionBlue = Color(0xFF0284C7);

  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final Map<int, GlobalKey> _messageKeys = <int, GlobalKey>{};
  List<ChatMessage> _messages = const <ChatMessage>[];
  List<PlatformFile> _attachments = const <PlatformFile>[];
  bool _isLoading = true;
  bool _isSending = false;
  Timer? _pollingTimer;
  bool _scrolledToBottom = false;
  ChatMessage? _selectedMessage;
  ChatMessage? _replyToMessage;
  int? _highlightedMessageId;

  @override
  void initState() {
    super.initState();
    _load();
    final Duration interval = widget.pollInterval ?? const Duration(seconds: 4);
    _pollingTimer = Timer.periodic(interval, (_) => _load(silent: true));
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    _scrollController.dispose();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!mounted) return;
    if (!silent) setState(() => _isLoading = true);
    try {
      final List<ChatMessage> messages = widget.messageLoader != null
          ? await widget.messageLoader!(widget.room.id)
          : await RoomChatService.fetchMessages(
              widget.room.id,
              client: widget.httpClient,
            );
      if (!mounted) return;
      setState(() {
        final Set<int> serverIds = messages
            .where((ChatMessage m) => m.id > 0)
            .map((ChatMessage m) => m.id)
            .toSet();
        final List<ChatMessage> lokalBelumAda = _messages.where((ChatMessage m) {
          if (m.id == 0) return true;
          return !serverIds.contains(m.id);
        }).toList();
        _messages = <ChatMessage>[...messages, ...lokalBelumAda];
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
    final String text = _controller.text.trim();
    final bool adaLampiran = _attachments.isNotEmpty;
    if ((text.isEmpty && !adaLampiran) || _isSending) return;
    setState(() => _isSending = true);
    final ChatMessage? replyTo = _replyToMessage;
    try {
      late ChatMessage message;
      if (!adaLampiran) {
        message = widget.messageSender != null
            ? await widget.messageSender!(widget.room.id, text)
            : await RoomChatService.sendMessage(
                widget.room.id,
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
            ? await widget.attachmentSender!(widget.room.id, text, uploads)
            : await RoomChatService.sendMessageWithAttachments(
                widget.room.id,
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
      ChatMessage message, String text) async {
    try {
      final bool isMine = _isMine(message);
      final DateTime now = DateTime.now();

      final ChatRoom updatedRoom = ChatRoom(
        id: widget.room.id,
        name: widget.room.name,
        peerName: widget.room.peerName,
        peerRole: widget.room.peerRole,
        peerEmployeeId: widget.room.peerEmployeeId,
        lastMessage: text,
        isGroup: widget.room.isGroup,
      );

      final ChatConversation conversation =
          ChatConversation.fromRoom(
            updatedRoom,
            lastMessageAt: now,
            unreadCount: isMine ? 0 : 1,
          );

      if (isMine) {
        await RoomChatService.saveConversation(conversation);
      } else {
        await RoomChatService.incrementUnread(widget.room.id);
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
    final bool hasOffset = normalized.endsWith('Z') ||
        normalized.endsWith('z') ||
        RegExp(r'[+-]\d{2}:?\d{2}$').hasMatch(normalized);
    try {
      final DateTime parsed = DateTime.parse(normalized);
      if (hasOffset) return parsed.toLocal();
      return DateTime.parse('${normalized}Z').toLocal();
    } catch (_) {
      final String fallback = normalized.replaceFirst(' ', 'T');
      final bool fbOffset = fallback.endsWith('Z') ||
          fallback.endsWith('z') ||
          RegExp(r'[+-]\d{2}:?\d{2}$').hasMatch(fallback);
      try {
        return fbOffset
            ? DateTime.parse(fallback).toLocal()
            : DateTime.parse('${fallback}Z').toLocal();
      } catch (_) {
        return null;
      }
    }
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
        widget.room.id,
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
        widget.room.id,
        msg.id,
        client: widget.httpClient,
      );
      if (!mounted) return;
      final int readCount = info.readCount > 0 ? info.readCount : info.readers.length;
      final int total = info.totalRecipients;
      final String ringkasan = widget.room.isGroup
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
                Text('Waktu kirim: ${_formatTime(info.message)}',
                    style: const TextStyle(color: AppColors.textSecondary)),
                const SizedBox(height: 4),
                Text(ringkasan,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                if (info.readers.isEmpty)
                  const Text('Belum ada data pembaca.',
                      style: TextStyle(color: AppColors.textSecondary))
                else
                  Flexible(
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: info.readers.length,
                      itemBuilder: (BuildContext context, int index) {
                        final ChatMessageReader r = info.readers[index];
                        String jam = r.readAt;
                        try {
                          jam = DateFormat('HH:mm', 'id_ID')
                              .format(DateTime.parse(r.readAt).toLocal());
                        } catch (_) {}
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(r.name),
                          subtitle: Text(r.role.isEmpty ? '-' : r.role),
                          trailing: Text(jam,
                              style: const TextStyle(
                                  color: AppColors.textSecondary)),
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
      if (!mounted) return;
      final List<ChatRoom> targets = <ChatRoom>[];
      final Set<String> seen = <String>{};
      for (final ChatRoom r in rooms) {
        if (r.id == widget.room.id) continue;
        if (seen.add(r.id)) targets.add(r);
      }
      if (targets.isEmpty) {
        AppToast.error('Tidak ada tujuan penerusan.');
        return;
      }
      final Set<String> selectedIds = <String>{};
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
            final List<ChatRoom> filtered = targets.where((ChatRoom r) {
              if (query.isEmpty) return true;
              final String name = r.isGroup
                  ? r.name
                  : (r.peerName.isNotEmpty ? r.peerName : r.name);
              return name.toLowerCase().contains(query.toLowerCase());
            }).toList();
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                    20, 16, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
                child: SizedBox(
                  height: MediaQuery.of(context).size.height * 0.65,
                  child: Column(
                    children: <Widget>[
                      const Text('Teruskan Pesan',
                          style: TextStyle(
                              fontSize: 18, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 12),
                      TextField(
                        decoration: const InputDecoration(
                          hintText: 'Cari...',
                          prefixIcon: Icon(Icons.search),
                          isDense: true,
                        ),
                        onChanged: (String v) => setSheet(() => query = v),
                      ),
                      const SizedBox(height: 8),
                      Expanded(
                        child: ListView.builder(
                          itemCount: filtered.length,
                          itemBuilder: (BuildContext context, int index) {
                            final ChatRoom r = filtered[index];
                            final String name = r.isGroup
                                ? r.name
                                : (r.peerName.isNotEmpty ? r.peerName : r.name);
                            final bool checked = selectedIds.contains(r.id);
                            return CheckboxListTile(
                              value: checked,
                              title: Text(name),
                              subtitle: Text(r.isGroup
                                  ? 'Ruang Obrolan Karyawan'
                                  : r.peerRole),
                              onChanged: (bool? v) => setSheet(() {
                                if (v == true) {
                                  selectedIds.add(r.id);
                                } else {
                                  selectedIds.remove(r.id);
                                }
                              }),
                            );
                          },
                        ),
                      ),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: selectedIds.isEmpty
                              ? null
                              : () => Navigator.pop(context, true),
                          child: Text('Kirim (${selectedIds.length})'),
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
      await RoomChatService.forwardMessage(
        widget.room.id,
        msg.id,
        selectedIds.toList(),
        client: widget.httpClient,
      );
      if (!mounted) return;
      AppToast.success('Pesan diteruskan');
    } catch (e) {
      if (!mounted) return;
      AppToast.error(e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final String title = widget.room.isGroup
        ? widget.room.name
        : (widget.room.peerName.isEmpty ? widget.room.name : widget.room.peerName);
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
              title: Text('1'),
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
                  itemBuilder: (BuildContext context) => const <PopupMenuEntry<String>>[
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
              title: Column(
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
                              fontSize: 17, fontWeight: FontWeight.w800),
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
                  if (widget.room.peerRole.isNotEmpty)
                    Text(
                      widget.room.peerRole,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                ],
              ),
              leading: _GroupAvatar(
                room: widget.room,
                size: 34,
              ),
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
      items.add(
        KeyedSubtree(
          key: key,
          child: _ChatBubble(
            message: message,
            mine: _isMine(message),
            time: _formatTime(message),
            isGroup: widget.room.isGroup,
            selected: _selectedMessage?.id == message.id && message.id != 0,
            highlighted: _highlightedMessageId == msgKeyId,
            onLongPress: () => _enterSelection(message),
            onTap: () {
              if (_selectedMessage != null) {
                _exitSelection();
              }
            },
            onReplyTap: (int id) => _scrollToMessage(id),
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
        border: Border(
          top: BorderSide(color: AppColors.border),
        ),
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
                          style: const TextStyle(color: AppColors.textSecondary),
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
                        .where(
                          (MapEntry<int, PlatformFile> e) => e.key != i,
                        )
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
                child: TextField(
                  controller: _controller,
                  minLines: 1,
                  maxLines: 4,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _send(),
                  decoration: InputDecoration(
                    hintText: 'Ketik pesan...',
                    filled: true,
                    fillColor: AppColors.field,
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide.none,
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
  const _GroupAvatar({
    required this.room,
    this.size = 34,
  });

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
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: room.isGroup ? AppColors.primaryGradient : null,
        color: room.isGroup ? null : AppColors.primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Center(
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
      ),
    );
  }
}

class _ChatBubble extends StatelessWidget {
  const _ChatBubble({
    required this.message,
    required this.mine,
    required this.time,
    required this.isGroup,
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
  final bool selected;
  final bool highlighted;
  final VoidCallback? onLongPress;
  final VoidCallback? onTap;
  final ValueChanged<int>? onReplyTap;

  static const Color _senderColor = Color(0xFFDCF8C6);
  static const Color _checkBlue = Color(0xFF0284C7);

  @override
  Widget build(BuildContext context) {
    final double maxW = MediaQuery.of(context).size.width * 0.75;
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
                color: highlighted
                    ? const Color(0xFFFFF59D)
                    : (mine ? _senderColor : Colors.white),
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
                    color: Colors.black.withValues(alpha: selected ? 0.08 : 0.05),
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
                        bottomLeft:
                            mine ? const Radius.circular(14) : Radius.zero,
                        bottomRight:
                            mine ? Radius.zero : const Radius.circular(14),
                      ),
                    )
                  : null,
              child: Column(
                crossAxisAlignment:
                    mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                children: <Widget>[
                  if (!mine && message.senderName.isNotEmpty && isGroup)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: Text(
                        message.senderName,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF128C7E),
                        ),
                      ),
                    ),
                  if (message.replyPreview != null || message.replyToId != null)
                    _replyQuote(context),
                  if (message.message.isNotEmpty)
                    Text(
                      message.message,
                      style: const TextStyle(
                        fontSize: 14.5,
                        color: AppColors.textPrimary,
                        height: 1.35,
                      ),
                    ),
                  if (message.attachment != null) ...<Widget>[
                    const SizedBox(height: 6),
                    _attachmentCard(context, message.attachment!),
                  ],
                  const SizedBox(height: 2),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: <Widget>[
                      Text(
                        time,
                        style: TextStyle(
                          fontSize: 10.5,
                          color: AppColors.textSecondary.withValues(alpha: 0.85),
                        ),
                      ),
                      if (mine) ...<Widget>[
                        const SizedBox(width: 4),
                        Icon(
                          message.isReadByAll ? Icons.done_all : Icons.done,
                          size: 15,
                          color: _checkBlue,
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
    return GestureDetector(
      onTap: message.replyToId != null ? () => onReplyTap?.call(message.replyToId!) : null,
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(8),
          border: const Border(left: BorderSide(color: _checkBlue, width: 3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: _checkBlue,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _attachmentCard(BuildContext context, ChatAttachment attachment) {
    final String mime = attachment.mime.isNotEmpty
        ? attachment.mime
        : HrTicketService.mimeFromExtension(
            attachment.fileName.split('.').last.toLowerCase(),
          );
    final bool isImage = mime.startsWith('image/');
    final bool bisaDibuka = attachment.url.startsWith('http');

    if (isImage && bisaDibuka) {
      return GestureDetector(
        onTap: () => _showImagePreview(context, attachment.url),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.network(
            attachment.url,
            width: 220,
            height: 160,
            fit: BoxFit.cover,
            cacheWidth: 900,
            loadingBuilder: (BuildContext c, Widget child, ImageChunkEvent? p) {
              if (p == null) return child;
              return Container(
                width: 220,
                height: 160,
                color: Colors.black12,
                alignment: Alignment.center,
                child: const CircularProgressIndicator(strokeWidth: 2),
              );
            },
            errorBuilder: (_, _, _) => _fileCard(attachment, bisaDibuka),
          ),
        ),
      );
    }
    return _fileCard(attachment, bisaDibuka);
  }

  Widget _fileCard(ChatAttachment attachment, bool bisaDibuka) {
    final String mime = attachment.mime.isNotEmpty
        ? attachment.mime
        : HrTicketService.mimeFromExtension(
            attachment.fileName.split('.').last.toLowerCase(),
          );
    final bool isVideo = mime.startsWith('video/');
    final bool isImage = mime.startsWith('image/');
    return InkWell(
      onTap: bisaDibuka ? () => _openAttachment(attachment) : null,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.border),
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
              color: AppColors.primary,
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
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  Text(
                    isVideo ? 'Video' : isImage ? 'Foto' : 'Dokumen',
                    style: const TextStyle(
                      fontSize: 10.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            if (bisaDibuka)
              const Padding(
                padding: EdgeInsets.only(left: 6),
                child: Icon(Icons.open_in_new_rounded,
                    size: 16, color: AppColors.primary),
              ),
          ],
        ),
      ),
    );
  }

  void _showImagePreview(BuildContext context, String url) {
    showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => Dialog(
        insetPadding: const EdgeInsets.all(12),
        backgroundColor: Colors.black,
        child: Stack(
          children: <Widget>[
            InteractiveViewer(
              child: Image.network(url, fit: BoxFit.contain),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: IconButton(
                icon: const Icon(Icons.close, color: Colors.white),
                onPressed: () => Navigator.of(ctx).pop(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openAttachment(ChatAttachment attachment) async {
    final Uri uri = Uri.parse(attachment.url);
    try {
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        AppToast.error('Tidak dapat membuka lampiran.');
      }
    } catch (_) {
      AppToast.error('Tautan lampiran tidak valid.');
    }
  }
}
