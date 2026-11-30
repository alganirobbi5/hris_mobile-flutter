import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import '../services/app_session.dart';
import '../services/hr_ticket_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_refresh_indicator.dart';
import '../widgets/app_toast.dart';
import '../widgets/glass_app_bar.dart';
import '../widgets/section_card.dart';
import '../widgets/status_badge.dart';

typedef HrTicketDetailLoader = Future<HrTicketDetail> Function(int ticketId);
typedef HrTicketStatusUpdater = Future<void> Function(int id, String status);
typedef HrTicketMessageSender = Future<HrTicketMessage> Function(
  int id,
  String message,
);
typedef HrTicketFileUploader = Future<HrTicketAttachment> Function(
  int id,
  String fileName,
  String mime,
  String dataUrl,
);

class HrTicketDetailScreen extends StatefulWidget {
  const HrTicketDetailScreen({
    super.key,
    required this.ticket,
    this.isHr = false,
    this.httpClient,
    this.detailLoader,
    this.statusUpdater,
    this.messageSender,
    this.fileUploader,
    this.pollInterval = const Duration(seconds: 6),
  });

  final HrTicket ticket;
  final bool isHr;
  final http.Client? httpClient;
  final HrTicketDetailLoader? detailLoader;
  final HrTicketStatusUpdater? statusUpdater;
  final HrTicketMessageSender? messageSender;
  final HrTicketFileUploader? fileUploader;
  final Duration? pollInterval;

  @override
  State<HrTicketDetailScreen> createState() => _HrTicketDetailScreenState();
}

class _HrTicketDetailScreenState extends State<HrTicketDetailScreen> {
  final TextEditingController _chatController = TextEditingController();
  late HrTicket _ticket;
  List<HrTicketMessage> _messages = const <HrTicketMessage>[];
  List<HrTicketAttachment> _attachments = const <HrTicketAttachment>[];
  bool _isLoading = true;
  bool _isSending = false;
  Timer? _pollingTimer;

  @override
  void initState() {
    super.initState();
    _ticket = widget.ticket;
    _attachments = widget.ticket.attachments;
    _load();
    final Duration? interval = widget.pollInterval;
    if (interval != null) {
      _pollingTimer = Timer.periodic(
        interval,
        (_) => _load(silent: true),
      );
    }
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    _chatController.dispose();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!mounted) return;
    if (!silent) setState(() => _isLoading = true);
    try {
      final HrTicketDetail detail = widget.detailLoader != null
          ? await widget.detailLoader!(widget.ticket.id)
          : await HrTicketService.fetchDetail(
              widget.ticket.id,
              client: widget.httpClient,
            );
      if (!mounted) return;
      setState(() {
        _ticket = detail.ticket;
        _messages = detail.messages;
        if (detail.attachments.isNotEmpty) {
          _attachments = detail.attachments;
        } else if (_attachments.isEmpty) {
          _attachments = widget.ticket.attachments;
        }
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  Future<void> _updateStatus(String status) async {
    final HrTicket previous = _ticket;
    setState(() {
      _ticket = HrTicket(
        id: previous.id,
        number: previous.number,
        type: previous.type,
        reason: previous.reason,
        status: status,
        employeeName: previous.employeeName,
        employeeId: previous.employeeId,
        createdAt: previous.createdAt,
        attachments: previous.attachments,
      );
    });
    try {
      if (widget.statusUpdater != null) {
        await widget.statusUpdater!(widget.ticket.id, status);
      } else {
        await HrTicketService.updateStatus(
          widget.ticket.id,
          status,
          client: widget.httpClient,
        );
      }
      if (!mounted) return;
      AppToast.success('Pipeline tiket diperbarui.');
    } catch (_) {
      if (!mounted) return;
      setState(() => _ticket = previous);
      AppToast.error('Gagal memperbarui pipeline tiket.');
    }
  }

  Future<void> _pickAndAttach() async {
    try {
      final FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: <String>[
          'pdf', 'png', 'jpg', 'jpeg', 'doc', 'docx', 'xls', 'xlsx',
        ],
        withData: true,
      );
      if (!mounted || result == null || result.files.isEmpty) return;
      final PlatformFile file = result.files.single;
      List<int>? bytes = file.bytes;
      if (bytes == null && file.path != null && file.path!.isNotEmpty) {
        try {
          bytes = await File(file.path!).readAsBytes();
        } catch (_) {
          bytes = null;
        }
      }
      if (bytes == null) {
        AppToast.error('Gagal membaca file yang dipilih.');
        return;
      }
      final String ext = (file.extension ?? '').toLowerCase();
      final String mime = _mimeFromExtension(ext);
      final String dataUrl = 'data:$mime;base64,${base64Encode(bytes)}';
      final HrTicketAttachment attachment = widget.fileUploader != null
          ? await widget.fileUploader!(
              widget.ticket.id,
              file.name,
              mime,
              dataUrl,
            )
          : await HrTicketService.attachFile(
              ticketId: widget.ticket.id,
              fileName: file.name,
              mime: mime,
              dataUrl: dataUrl,
              client: widget.httpClient,
            );
      if (!mounted) return;
      setState(() {
        _attachments = <HrTicketAttachment>[..._attachments, attachment];
        _messages = <HrTicketMessage>[
          ..._messages,
          HrTicketMessage(
            id: attachment.id > 0 ? -attachment.id : 0,
            message: 'Lampiran: ${attachment.fileName}',
            senderName: AppSession.username ?? 'HR',
            senderRole: 'hr',
            attachment: attachment,
          ),
        ];
      });
      AppToast.success('Lampiran berhasil diunggah.');
    } catch (_) {
      if (!mounted) return;
      AppToast.error('Gagal mengunggah lampiran.');
    }
  }

  Future<void> _sendMessage() async {
    final String text = _chatController.text.trim();
    if (text.isEmpty || _isSending) return;
    setState(() => _isSending = true);
    try {
      final HrTicketMessage message = widget.messageSender != null
          ? await widget.messageSender!(widget.ticket.id, text)
          : await HrTicketService.sendMessage(
              widget.ticket.id,
              text,
              client: widget.httpClient,
            );
      if (!mounted) return;
      setState(() {
        _messages = <HrTicketMessage>[..._messages, message];
        _chatController.clear();
        _isSending = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isSending = false);
      AppToast.error('Gagal mengirim pesan.');
    }
  }

  Future<void> _openAttachment(HrTicketAttachment attachment) async {
    final String url = attachment.url.trim();
    if (!url.startsWith('http')) {
      AppToast.info('Lampiran tersimpan sebagai data file: ${attachment.fileName}');
      return;
    }
    try {
      final Uri uri = Uri.parse(url);
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        AppToast.error('Tidak dapat membuka lampiran.');
      }
    } catch (_) {
      AppToast.error('Tautan lampiran tidak valid.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: GlassAppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Text('Detail Tiket', style: TextStyle(fontSize: 19)),
            Text(
              _ticket.number,
              style: const TextStyle(
                fontSize: 11.5,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
      body: SafeArea(
        top: false,
        child: AppRefreshIndicator(
          onRefresh: () => _load(),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
            children: <Widget>[
              SectionCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            _ticket.type,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        StatusBadge(
                          label: _ticket.statusLabel,
                          color: AppColors.primary,
                        ),
                      ],
                    ),
                    if (_ticket.employeeName.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 5),
                      Text(
                        _ticket.employeeName,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                    if (_ticket.reason.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 10),
                      Text(
                        _ticket.reason,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Pipeline Proses',
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              SectionCard(
                padding: const EdgeInsets.all(14),
                child: _buildPipeline(),
              ),
              if (widget.isHr) ...<Widget>[
                const SizedBox(height: 10),
                _buildHrControls(),
              ],
              if (_attachments.isNotEmpty) ...<Widget>[
                const SizedBox(height: 12),
                const Text(
                  'Lampiran HR',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                for (final HrTicketAttachment attachment in _attachments)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _buildAttachmentCard(attachment),
                  ),
              ],
              const SizedBox(height: 16),
              const Text(
                'Chat Tiket',
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              if (_isLoading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_messages.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    'Belum ada pesan. Mulai diskusi dengan HR.',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                )
              else
                for (final HrTicketMessage message in _messages)
                  _buildChatBubble(message),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      controller: _chatController,
                      minLines: 1,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        hintText: 'Tulis pesan...',
                        prefixIcon: Icon(Icons.chat_bubble_outline_rounded),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    tooltip: 'Kirim pesan',
                    onPressed: _isSending ? null : _sendMessage,
                    icon: const Icon(Icons.send_rounded),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPipeline() {
    final int current = _ticket.stageIndex;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        for (int i = 0; i < hrTicketPipeline.length; i++) ...<Widget>[
          if (i > 0)
            Expanded(
              child: Container(
                margin: const EdgeInsets.only(top: 13),
                height: 2,
                color: i <= current ? AppColors.primary : AppColors.border,
              ),
            ),
          _PipelineStep(
            label: hrTicketPipelineLabels[hrTicketPipeline[i]] ??
                hrTicketPipeline[i],
            done: i <= current,
            active: i == current,
          ),
        ],
      ],
    );
  }

  Widget _buildHrControls() {
    return SectionCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const Text(
            'Kontrol HR',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: _ticket.status,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Ubah Pipeline Proses',
              prefixIcon: Icon(Icons.settings_suggest_outlined),
            ),
            items: hrTicketPipeline
                .map(
                  (String status) => DropdownMenuItem<String>(
                    value: status,
                    child: Text(
                      hrTicketPipelineLabels[status] ?? status,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                )
                .toList(),
            onChanged: (String? value) {
              if (value != null) _updateStatus(value);
            },
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _pickAndAttach,
            icon: const Icon(Icons.attach_file_rounded, size: 18),
            label: const Text('Lampirkan File (Attach)'),
          ),
        ],
      ),
    );
  }

  Widget _buildAttachmentCard(HrTicketAttachment attachment) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.field,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: <Widget>[
          Icon(
            attachment.mime.startsWith('image/')
                ? Icons.image_outlined
                : Icons.description_outlined,
            color: AppColors.primary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  attachment.fileName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                if (attachment.uploadedByName.isNotEmpty)
                  Text(
                    attachment.uploadedByName,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
                  ),
              ],
            ),
          ),
          TextButton(
            onPressed: () => _openAttachment(attachment),
            child: const Text('Buka'),
          ),
        ],
      ),
    );
  }

  Widget _buildChatBubble(HrTicketMessage message) {
    final String role = message.senderRole.trim().toLowerCase();
    final bool mine = widget.isHr
        ? role == 'hr'
        : role != 'hr' || message.senderName == (AppSession.username ?? '');
    final Alignment alignment =
        mine ? Alignment.centerRight : Alignment.centerLeft;
    final Color background = mine ? AppColors.primary : AppColors.field;
    final Color foreground = mine ? Colors.white : AppColors.textPrimary;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Align(
        alignment: alignment,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 300),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: mine
                  ? CrossAxisAlignment.end
                  : CrossAxisAlignment.start,
              children: <Widget>[
                if (!mine)
                  Text(
                    message.senderName.isEmpty ? 'HR' : message.senderName,
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary,
                    ),
                  ),
                if (!mine && role.isNotEmpty)
                  Text(
                    role,
                    style: const TextStyle(
                      fontSize: 9.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                if (message.message.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 4),
                  Text(
                    message.message,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: foreground,
                    ),
                  ),
                ],
                if (message.attachment != null) ...<Widget>[
                  const SizedBox(height: 8),
                  _buildAttachmentCard(message.attachment!),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String _mimeFromExtension(String ext) {
    switch (ext) {
      case 'pdf':
        return 'application/pdf';
      case 'png':
        return 'image/png';
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      case 'doc':
        return 'application/msword';
      case 'docx':
        return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
      case 'xls':
        return 'application/vnd.ms-excel';
      case 'xlsx':
        return 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
      default:
        return 'application/octet-stream';
    }
  }
}

class _PipelineStep extends StatelessWidget {
  const _PipelineStep({
    required this.label,
    required this.done,
    required this.active,
  });

  final String label;
  final bool done;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 68,
      child: Column(
        children: <Widget>[
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: done ? AppColors.primary : AppColors.field,
              border: Border.all(
                color: done ? AppColors.primary : AppColors.border,
                width: 1.5,
              ),
            ),
            child: Icon(
              done ? Icons.check_rounded : Icons.circle_outlined,
              size: 15,
              color: done ? Colors.white : AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: active ? FontWeight.w800 : FontWeight.w600,
              color: done ? AppColors.primary : AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
