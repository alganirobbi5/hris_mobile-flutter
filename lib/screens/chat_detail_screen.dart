import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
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
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  List<ChatMessage> _messages = const <ChatMessage>[];
  List<PlatformFile> _attachments = const <PlatformFile>[];
  bool _isLoading = true;
  bool _isSending = false;
  Timer? _pollingTimer;
  bool _scrolledToBottom = false;

  @override
  void initState() {
    super.initState();
    _load();
    final Duration? interval = widget.pollInterval;
    if (interval != null) {
      _pollingTimer = Timer.periodic(interval, (_) => _load(silent: true));
    }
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
      if (!_scrolledToBottom && _messages.isNotEmpty) {
        _scrolledToBottom = true;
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
    final List<PlatformFile> picked = await pickTicketFiles();
    if (!mounted || picked.isEmpty) return;
    setState(() {
      _attachments = <PlatformFile>[..._attachments, ...picked];
    });
  }

  Future<void> _send() async {
    final String text = _controller.text.trim();
    final bool adaLampiran = _attachments.isNotEmpty;
    if ((text.isEmpty && !adaLampiran) || _isSending) return;
    setState(() => _isSending = true);
    try {
      late ChatMessage message;
      if (!adaLampiran) {
        message = widget.messageSender != null
            ? await widget.messageSender!(widget.room.id, text)
            : await RoomChatService.sendMessage(
                widget.room.id,
                text,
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
            attachment: ChatAttachment(
              fileName: uploads.first.name,
              url: '',
              mime: uploads.first.mime,
            ),
          );
        }
      }
      if (!mounted) return;
      setState(() {
        _messages = <ChatMessage>[..._messages, message];
        _controller.clear();
        _attachments = const <PlatformFile>[];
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
    if (message.senderName == 'Saya' || message.id == -1) return true;
    final String sender = message.senderName.trim().toLowerCase();
    if (sender.isEmpty) return false;
    return sender == (AppSession.username ?? '').trim().toLowerCase() ||
        sender == (AppSession.name ?? '').trim().toLowerCase();
  }

  String _formatTime(String? createdAt) {
    if (createdAt == null || createdAt.isEmpty) return '';
    try {
      final DateTime date = DateTime.parse(createdAt);
      return DateFormat('HH:mm', 'id_ID').format(date);
    } catch (_) {
      return '';
    }
  }

  String? _dateSeparator(DateTime? date) {
    if (date == null) return null;
    final DateTime now = DateTime.now();
    final DateTime today = DateTime(now.year, now.month, now.day);
    final DateTime yesterday =
        today.subtract(const Duration(days: 1));
    final DateTime messageDate = DateTime(date.year, date.month, date.day);
    if (messageDate == today) return 'Hari Ini';
    if (messageDate == yesterday) return 'Kemarin';
    return DateFormat('dd MMM yyyy', 'id_ID').format(date);
  }

  DateTime? _parseCreatedAt(String? createdAt) {
    if (createdAt == null || createdAt.isEmpty) return null;
    try {
      return DateTime.parse(createdAt);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final String title = widget.room.isGroup
        ? widget.room.name
        : (widget.room.peerName.isEmpty ? widget.room.name : widget.room.peerName);
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: GlassAppBar(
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
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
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
      final DateTime? messageTime = _parseCreatedAt(message.createdAt);
      final String? separator = _dateSeparator(messageTime);
      if (separator != null && separator != lastSeparator) {
        items.add(_buildDateSeparatorWidget(separator));
        lastSeparator = separator;
      }
      items.add(
        _ChatBubble(
          message: message,
          mine: _isMine(message),
          time: _formatTime(message.createdAt),
        ),
      );
    }
    return items;
  }

  Widget _buildDateSeparatorWidget(String date) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Divider(
              color: AppColors.border,
              thickness: 1,
            ),
          ),
          const SizedBox(width: 12),
          Text(
            date,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Divider(
              color: AppColors.border,
              thickness: 1,
            ),
          ),
        ],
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
                tooltip: 'Lampirkan File / Foto / Video',
                onPressed: _pickAttachments,
                icon: const Icon(Icons.attach_file),
                color: AppColors.primary,
              ),
              Expanded(
                child: TextField(
                  controller: _controller,
                  minLines: 1,
                  maxLines: 4,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _send(),
                  decoration: const InputDecoration(
                    hintText: 'Ketik pesan...',
                    prefixIcon: Icon(Icons.chat_bubble_outline_rounded),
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
  });

  final ChatMessage message;
  final bool mine;
  final String time;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Align(
        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 0.75),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: mine ? AppColors.primary : AppColors.field,
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(18),
                topRight: const Radius.circular(18),
                bottomLeft: mine ? const Radius.circular(18) : Radius.zero,
                bottomRight: mine ? Radius.zero : const Radius.circular(18),
              ),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: (mine ? AppColors.primary : AppColors.textPrimary)
                      .withValues(alpha: 0.1),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment:
                  mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
              children: <Widget>[
                if (!mine && message.senderName.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          message.senderName,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: AppColors.primary,
                          ),
                        ),
                        if (message.senderRole.isNotEmpty) ...<Widget>[
                          const SizedBox(width: 6),
                          Text(
                            message.senderRole,
                            style: const TextStyle(
                              fontSize: 9.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                if (message.message.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 2),
                  Text(
                    message.message,
                    style: TextStyle(
                      fontSize: 14,
                      color: mine ? Colors.white : AppColors.textPrimary,
                      height: 1.35,
                    ),
                  ),
                ],
                if (message.attachment != null) ...<Widget>[
                  const SizedBox(height: 10),
                  _attachmentCard(message.attachment!),
                ],
                const SizedBox(height: 6),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment:
                      mine ? MainAxisAlignment.end : MainAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      time,
                      style: TextStyle(
                        fontSize: 10,
                        color: mine ? Colors.white70 : AppColors.textSecondary,
                      ),
                    ),
                    if (mine) ...<Widget>[
                      const SizedBox(width: 6),
                      const Icon(
                        Icons.done_all_rounded,
                        size: 14,
                        color: Colors.white70,
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _attachmentCard(ChatAttachment attachment) {
    final String mime = attachment.mime.isNotEmpty
        ? attachment.mime
        : HrTicketService.mimeFromExtension(
            attachment.fileName.split('.').last.toLowerCase(),
          );
    final bool isImage = mime.startsWith('image/');
    final bool isVideo = mime.startsWith('video/');
    final bool bisaDibuka = attachment.url.startsWith('http');
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: mine ? Colors.white.withValues(alpha: 0.15) : AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              width: 48,
              height: 48,
              child: isImage && bisaDibuka
                  ? Image.network(
                      attachment.url,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) =>
                          const Icon(Icons.image_outlined),
                    )
                  : Icon(
                      isVideo
                          ? Icons.video_file_rounded
                          : isImage
                              ? Icons.image_outlined
                              : Icons.description_outlined,
                      color: mine ? Colors.white : AppColors.primary,
                    ),
            ),
          ),
          const SizedBox(width: 10),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 180),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  attachment.fileName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: mine ? Colors.white : AppColors.textPrimary,
                  ),
                ),
                Text(
                  isVideo ? 'Video' : isImage ? 'Foto' : 'Dokumen',
                  style: TextStyle(
                    fontSize: 10.5,
                    color: mine ? Colors.white70 : AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          if (bisaDibuka)
            InkWell(
              onTap: () => _openAttachment(attachment),
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Icon(
                  Icons.open_in_new_rounded,
                  size: 16,
                  color: mine ? Colors.white : AppColors.primary,
                ),
              ),
            ),
        ],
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
