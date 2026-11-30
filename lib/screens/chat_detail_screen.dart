import 'dart:async';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../services/app_session.dart';
import '../services/room_chat_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_refresh_indicator.dart';
import '../widgets/app_toast.dart';
import '../widgets/glass_app_bar.dart';

typedef ChatMessageLoader = Future<List<ChatMessage>> Function(String roomId);
typedef ChatMessageSender = Future<ChatMessage> Function(
  String roomId,
  String message,
);

class ChatDetailScreen extends StatefulWidget {
  const ChatDetailScreen({
    super.key,
    required this.room,
    this.httpClient,
    this.messageLoader,
    this.messageSender,
    this.pollInterval = const Duration(seconds: 5),
  });

  final ChatRoom room;
  final http.Client? httpClient;
  final ChatMessageLoader? messageLoader;
  final ChatMessageSender? messageSender;
  final Duration? pollInterval;

  @override
  State<ChatDetailScreen> createState() => _ChatDetailScreenState();
}

class _ChatDetailScreenState extends State<ChatDetailScreen> {
  final TextEditingController _controller = TextEditingController();
  List<ChatMessage> _messages = const <ChatMessage>[];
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

  Future<void> _send() async {
    final String text = _controller.text.trim();
    if (text.isEmpty || _isSending) return;
    setState(() => _isSending = true);
    try {
      final ChatMessage message = widget.messageSender != null
          ? await widget.messageSender!(widget.room.id, text)
          : await RoomChatService.sendMessage(
              widget.room.id,
              text,
              client: widget.httpClient,
            );
      if (!mounted) return;
      setState(() {
        _messages = <ChatMessage>[..._messages, message];
        _controller.clear();
        _isSending = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isSending = false);
      AppToast.error('Gagal mengirim pesan.');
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
              child: Row(
                children: <Widget>[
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
                const SizedBox(height: 3),
                Text(
                  message.message,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: mine ? Colors.white : AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
