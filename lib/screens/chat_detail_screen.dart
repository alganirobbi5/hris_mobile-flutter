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
      backgroundColor: const Color(0xFFEFEAE2),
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
          isGroup: widget.room.isGroup,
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
  });

  final ChatMessage message;
  final bool mine;
  final String time;
  final bool isGroup;

  static const Color _senderColor = Color(0xFFDCF8C6);

  @override
  Widget build(BuildContext context) {
    final double maxW = MediaQuery.of(context).size.width * 0.75;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Align(
        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxW),
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
            decoration: BoxDecoration(
              color: mine ? _senderColor : Colors.white,
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(14),
                topRight: const Radius.circular(14),
                bottomLeft: mine ? const Radius.circular(14) : Radius.zero,
                bottomRight: mine ? Radius.zero : const Radius.circular(14),
              ),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 4,
                  offset: const Offset(0, 1),
                ),
              ],
            ),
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
                        Icons.done_all_rounded,
                        size: 15,
                        color: Colors.blue.withValues(alpha: 0.7),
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
