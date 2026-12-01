import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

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
  List<ChatMessage> _messages = const <ChatMessage>[];
  List<PlatformFile> _attachments = const <PlatformFile>[];
  bool _isLoading = true;
  bool _isSending = false;
  Timer? _pollingTimer;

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
        final List<ChatMessage> pending = _messages
            .where((ChatMessage item) => item.id == 0)
            .toList();
        _messages = <ChatMessage>[...messages, ...pending];
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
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
     } catch (_) {
      if (!mounted) return;
      setState(() {
        _messages = <ChatMessage>[
          ..._messages,
          ChatMessage(
            id: 0,
            message: text,
            senderName: AppSession.username ?? 'Saya',
            senderRole: AppSession.role ?? '',
          ),
        ];
        _controller.clear();
        _attachments = const <PlatformFile>[];
        _isSending = false;
      });
    }
  }

  bool _isMine(ChatMessage message) {
    if (message.senderName == 'Saya' || message.id == -1) return true;
    final String sender = message.senderName.trim().toLowerCase();
    if (sender.isEmpty) return false;
    return sender == (AppSession.username ?? '').trim().toLowerCase() ||
        sender == (AppSession.name ?? '').trim().toLowerCase();
  }

  @override
  Widget build(BuildContext context) {
    final String title = widget.room.isGroup
        ? widget.room.name
        : (widget.room.peerName.isEmpty ? widget.room.name : widget.room.peerName);
    return Scaffold(
      appBar: GlassAppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(title, style: const TextStyle(fontSize: 17)),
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
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: <Widget>[
            Expanded(
              child: AppRefreshIndicator(
                onRefresh: () => _load(),
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  children: <Widget>[
                    if (_isLoading)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 20),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (_messages.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 24),
                        child: Text(
                          'Belum ada pesan. Mulai percakapan.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      )
                    else
                      for (final ChatMessage message in _messages)
                        _ChatBubble(
                          message: message,
                          mine: _isMine(message),
                        ),
                  ],
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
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
            ),
          ],
        ),
      ),
    );
  }
}

class _ChatBubble extends StatelessWidget {
  const _ChatBubble({required this.message, required this.mine});

  final ChatMessage message;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Align(
        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 290),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: mine ? AppColors.primary : AppColors.field,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment:
                  mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
              children: <Widget>[
                if (!mine && message.senderName.isNotEmpty)
                  Text(
                    message.senderName,
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary,
                    ),
                  ),
                if (!mine && message.senderRole.isNotEmpty)
                  Text(
                    message.senderRole,
                    style: const TextStyle(
                      fontSize: 9.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                if (message.message.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 3),
                  Text(
                    message.message,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: mine ? Colors.white : AppColors.textPrimary,
                    ),
                  ),
                ],
                if (message.attachment != null) ...<Widget>[
                  const SizedBox(height: 8),
                  _attachmentCard(message.attachment!),
                ],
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
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: mine ? Colors.white.withValues(alpha: 0.15) : AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              width: 40,
              height: 40,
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
          const SizedBox(width: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 170),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  attachment.fileName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: mine ? Colors.white : AppColors.textPrimary,
                  ),
                ),
                Text(
                  isVideo ? 'Video' : isImage ? 'Foto' : 'Dokumen',
                  style: TextStyle(
                    fontSize: 10,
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
