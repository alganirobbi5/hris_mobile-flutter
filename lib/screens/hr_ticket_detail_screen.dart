import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../models/lampiran_pengumuman.dart';
import '../widgets/lampiran_preview.dart';

import '../services/app_session.dart';
import '../services/hr_ticket_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_refresh_indicator.dart';
import '../widgets/app_toast.dart';
import '../widgets/glass_app_bar.dart';
import '../widgets/section_card.dart';
import '../widgets/ticket_attachment_preview.dart';

typedef HrTicketDetailLoader = Future<HrTicketDetail> Function(int ticketId);
typedef HrTicketMessageSender = Future<HrTicketMessage> Function(
  int id,
  String message,
);
typedef HrTicketDecisionUpdater = Future<void> Function(
  int id,
  String status,
  String note,
);
typedef HrTicketCloser = Future<void> Function(int id);

class HrTicketDetailScreen extends StatefulWidget {
  const HrTicketDetailScreen({
    super.key,
    required this.ticket,
    this.isHr = false,
    this.httpClient,
    this.detailLoader,
    this.messageSender,
    this.decisionUpdater,
    this.closer,
    this.pollInterval = const Duration(seconds: 6),
  });

  final HrTicket ticket;
  final bool isHr;
  final http.Client? httpClient;
  final HrTicketDetailLoader? detailLoader;
  final HrTicketMessageSender? messageSender;
  final HrTicketDecisionUpdater? decisionUpdater;
  final HrTicketCloser? closer;
  final Duration? pollInterval;

  @override
  State<HrTicketDetailScreen> createState() => _HrTicketDetailScreenState();
}

class _HrTicketDetailScreenState extends State<HrTicketDetailScreen> {
  final TextEditingController _chatController = TextEditingController();
  late HrTicket _ticket;
  List<HrTicketMessage> _messages = const <HrTicketMessage>[];
  List<HrTicketAttachment> _attachments = const <HrTicketAttachment>[];
  List<PlatformFile> _chatAttachments = const <PlatformFile>[];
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

  Future<void> _replyDecision(String status) async {
    final bool approve = status == 'approved';
    final String? note = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _KeputusanSheet(approve: approve),
    );
    if (note == null || !mounted) return;

    try {
      if (widget.decisionUpdater != null) {
        await widget.decisionUpdater!(_ticket.id, status, note);
      } else {
        await HrTicketService.replyAdminTicket(
          id: _ticket.id,
          status: status,
          hrReplyNote: note,
          replyFile: null,
          client: widget.httpClient,
        );
      }
      if (!mounted) return;
      AppToast.success(approve ? 'Pengajuan berhasil disetujui.' : 'Pengajuan berhasil ditolak.');
      await _load();
    } catch (e) {
      if (!mounted) return;
      AppToast.error(
        HrTicketService.pesanAman(
          e.toString().replaceFirst('Exception: ', ''),
          fallback: 'Gagal menyimpan keputusan.',
        ),
      );
    }
  }

  Future<void> _closeTicket() async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Tutup Tiket'),
        content: const Text(
          'Chat tiket akan ditutup dan tidak dapat digunakan kembali. Lanjutkan?',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Tutup Tiket'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final HrTicket previous = _ticket;
    setState(() => _ticket = previous.copyWith(status: 'locked', isChatLocked: true));
    try {
      if (widget.closer != null) {
        await widget.closer!(widget.ticket.id);
      } else {
        await HrTicketService.closeTicket(
          widget.ticket.id,
          client: widget.httpClient,
        );
      }
      if (!mounted) return;
      AppToast.success('Tiket berhasil ditutup.');
      await _load();
    } catch (e) {
      if (!mounted) return;
      setState(() => _ticket = previous);
      AppToast.error(
        HrTicketService.pesanAman(
          e.toString().replaceFirst('Exception: ', ''),
          fallback: 'Gagal menutup tiket.',
        ),
      );
    }
  }

  Future<void> _pickChatAttachments() async {
    final List<PlatformFile> rejected = <PlatformFile>[];
    final List<PlatformFile> picked = await pickTicketPhotos(rejected: rejected);
    if (!mounted || picked.isEmpty) {
      if (mounted && rejected.isNotEmpty) {
        AppToast.warning('Hanya foto JPG, PNG, atau WEBP yang diperbolehkan.');
      }
      return;
    }
    setState(() {
      _chatAttachments = <PlatformFile>[..._chatAttachments, ...picked];
    });
  }

  Future<void> _sendMessage() async {
    final String text = _chatController.text.trim();
    final bool adaLampiran = _chatAttachments.isNotEmpty;
    if ((text.isEmpty && !adaLampiran) || _isSending) return;
    setState(() => _isSending = true);
    try {
      late HrTicketMessage message;
      if (!adaLampiran && widget.messageSender != null) {
        message = await widget.messageSender!(widget.ticket.id, text);
      } else if (adaLampiran) {
        final List<HrTicketUpload> uploads = <HrTicketUpload>[];
        for (final PlatformFile file in _chatAttachments) {
          uploads.add(await toTicketPhotoUpload(file));
        }
        message = await HrTicketService.sendMessageWithAttachments(
          ticketId: widget.ticket.id,
          message: text,
          attachments: uploads,
          client: widget.httpClient,
        );
        if (message.attachment == null && uploads.isNotEmpty) {
          message = HrTicketMessage(
            id: message.id,
            message: message.message,
            senderName: message.senderName.isEmpty
                ? AppSession.username ?? ''
                : message.senderName,
            senderRole: message.senderRole,
            createdAt: message.createdAt,
            attachment: HrTicketAttachment(
              id: 0,
              fileName: uploads.first.name,
              url: '',
              mime: uploads.first.mime,
              uploadedByName: AppSession.username ?? '',
            ),
          );
        }
      } else {
        message = await HrTicketService.sendMessage(
          widget.ticket.id,
          text,
          client: widget.httpClient,
        );
      }
      if (!mounted) return;
      setState(() {
        _messages = <HrTicketMessage>[..._messages, message];
        _chatController.clear();
        _chatAttachments = const <PlatformFile>[];
        _isSending = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSending = false);
      AppToast.error(
        HrTicketService.pesanAman(
          e.toString().replaceFirst('Exception: ', ''),
          fallback: 'Gagal mengirim pesan.',
        ),
      );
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
              _buildHeaderCard(),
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
              const SizedBox(height: 12),
              _buildRequestDetailCard(),
              const SizedBox(height: 16),
              if (_ticket.bisaChat) ...<Widget>[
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
                if (_chatAttachments.isNotEmpty) ...<Widget>[
                  for (int i = 0; i < _chatAttachments.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: TicketAttachmentPreview(
                        file: _chatAttachments[i],
                        onRemove: () => setState(
                          () => _chatAttachments = _chatAttachments
                              .asMap()
                              .entries
                              .where((MapEntry<int, PlatformFile> e) => e.key != i)
                              .map((MapEntry<int, PlatformFile> e) => e.value)
                              .toList(),
                        ),
                      ),
                    ),
                  const SizedBox(height: 8),
                ],
                Row(
                  children: <Widget>[
                    IconButton(
                      tooltip: 'Lampirkan Foto',
                      onPressed: _pickChatAttachments,
                      icon: const Icon(Icons.attach_file),
                      color: AppColors.primary,
                    ),
                    Expanded(
                      child: TextField(
                        controller: _chatController,
                        minLines: 1,
                        maxLines: 4,
                        decoration: const InputDecoration(
                          hintText: 'Tulis pesan...',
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
              ] else
                SectionCard(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: <Widget>[
                      Icon(
                        _ticket.isChatLocked
                            ? Icons.lock_rounded
                            : Icons.chat_bubble_outline_rounded,
                        size: 18,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _chatStatusMessage(),
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderCard() {
    const Color color = AppColors.primary;
    final Color border = color.withValues(alpha: 0.22);
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x0C0F172A),
            blurRadius: 14,
            offset: Offset(0, 6),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: <Widget>[
          Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: <Color>[
                  color.withValues(alpha: 0.10),
                  AppColors.surface,
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Row(
              children: <Widget>[
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.confirmation_number_outlined,
                    size: 18,
                    color: color,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        _ticket.number.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                          color: color,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _ticket.type,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              children: <Widget>[
                _DetailNotch(color: border),
                Expanded(
                  child: LayoutBuilder(
                    builder: (
                      BuildContext context,
                      BoxConstraints constraints,
                    ) {
                      final int count = (constraints.maxWidth / 10).floor();
                      return Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: List<Widget>.generate(
                          count > 0 ? count : 8,
                          (_) => Container(
                            width: 4,
                            height: 1.2,
                            color: color.withValues(alpha: 0.28),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                _DetailNotch(color: border, right: true),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (_ticket.employeeName.isNotEmpty)
                  Row(
                    children: <Widget>[
                      const Icon(
                        Icons.person_outline_rounded,
                        size: 13,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          _ticket.employeeName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                if (_ticket.title.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 8),
                  Text(
                    _ticket.title,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      height: 1.25,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
                if (_ticket.reason.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 4),
                  Text(
                    _ticket.reason,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      height: 1.35,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Row(
                  children: <Widget>[
                    Icon(
                      Icons.calendar_today_outlined,
                      size: 12,
                      color: color.withValues(alpha: 0.85),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      _formatTanggal(_ticket.createdAt),
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPipeline() {
    final int current = _ticket.stageIndex.clamp(0, 2);
    final String grup = hrTicketStatusGroup(_ticket.status);
    final String keputusan = grup == 'rejected'
        ? 'Ditolak'
        : grup == 'approved'
            ? 'Disetujui'
            : 'Ditolak/Disetujui';
    final List<String> labels = <String>[
      'Diajukan',
      'Diproses HR',
      keputusan,
    ];
    final List<String> subtitles = <String>[
      '',
      'Menunggu keputusan HR',
      '',
    ];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        for (int i = 0; i < labels.length; i++) ...<Widget>[
          if (i > 0)
            Expanded(
              child: Container(
                margin: const EdgeInsets.only(top: 13),
                height: 2,
                color: i <= current ? AppColors.primary : AppColors.border,
              ),
            ),
          _PipelineStep(
            label: labels[i],
            subtitle: subtitles[i],
            done: i <= current,
            active: i == current,
            icon: i == 2
                ? (grup == 'approved'
                    ? Icons.check_circle_outline_rounded
                    : grup == 'rejected'
                        ? Icons.cancel_outlined
                        : null)
                : null,
          ),
        ],
      ],
    );
  }

  Widget _buildRequestDetailCard() {
    final String keterangan = _ticket.description.trim().isNotEmpty
        ? _ticket.description.trim()
        : _ticket.reason.trim();
    return SectionCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            'Keterangan / Detail Permintaan',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            keterangan.isEmpty ? '-' : keterangan,
            style: const TextStyle(
              fontSize: 12.5,
              color: AppColors.textSecondary,
              height: 1.4,
            ),
          ),
          if (_attachments.isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            const Text(
              'Lampiran',
              style: TextStyle(
                fontSize: 13,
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
        ],
      ),
    );
  }

  String _chatStatusMessage() {
    if (_ticket.isChatLocked) {
      return 'Chat telah ditutup oleh HR dan tidak dapat digunakan lagi.';
    }
    if (hrTicketStatusGroup(_ticket.status) == 'rejected') {
      return 'Chat tidak tersedia karena pengajuan ditolak HR.';
    }
    return 'Chat tersedia setelah pengajuan disetujui HR.';
  }

  String _formatTanggal(String value) {
    final String raw = value.trim();
    final RegExpMatch? match =
        RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(raw);
    if (match == null) return raw.isEmpty ? '-' : raw;
    final int tahun = int.tryParse(match.group(1) ?? '') ?? 0;
    final int bulan = int.tryParse(match.group(2) ?? '') ?? 0;
    final int hari = int.tryParse(match.group(3) ?? '') ?? 0;
    const List<String> namaBulan = <String>[
      'Januari',
      'Februari',
      'Maret',
      'April',
      'Mei',
      'Juni',
      'Juli',
      'Agustus',
      'September',
      'Oktober',
      'November',
      'Desember',
    ];
    if (bulan < 1 || bulan > 12 || hari < 1 || hari > 31) return raw;
    return '$hari ${namaBulan[bulan - 1]} $tahun';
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
          if (hrTicketStatusGroup(_ticket.status) == 'pending') ...<Widget>[
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => _replyDecision('approved'),
                    icon: const Icon(Icons.check_circle_outline, size: 18),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.success,
                      foregroundColor: Colors.white,
                    ),
                    label: const Text('Setujui'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _replyDecision('rejected'),
                    icon: const Icon(Icons.cancel_outlined, size: 18),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.danger,
                      side: const BorderSide(color: AppColors.danger),
                    ),
                    label: const Text('Tolak'),
                  ),
                ),
              ],
            ),
          ],
          if (_ticket.bisaChat) ...<Widget>[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _closeTicket,
              icon: const Icon(Icons.lock_outline, size: 18),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.danger,
                side: const BorderSide(color: AppColors.danger),
              ),
              label: const Text('Close Tiket'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAttachmentCard(HrTicketAttachment attachment) {
    final String url = attachment.url.trim();
    final String mime = attachment.mime.trim().isNotEmpty
        ? attachment.mime.trim()
        : LampiranPengumuman.mimeDariNama(attachment.fileName);
    final LampiranPengumuman lampiran = LampiranPengumuman(
      dataUrl: '',
      namaFile: attachment.fileName.isEmpty ? 'lampiran' : attachment.fileName,
      mime: mime,
      url: url.isEmpty ? null : url,
    );
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.field,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          LampiranPreview(
            lampiran: lampiran,
            compact: true,
            height: 140,
            allowPlayback: true,
            allowOpen: true,
            showDownload: true,
            showShare: true,
            shareText: attachment.fileName,
          ),
          if (attachment.uploadedByName.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                attachment.uploadedByName,
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.textSecondary,
                ),
              ),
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

}

class _PipelineStep extends StatelessWidget {
  const _PipelineStep({
    required this.label,
    required this.done,
    required this.active,
    this.subtitle = '',
    this.icon,
  });

  final String label;
  final bool done;
  final bool active;
  final String subtitle;
  final IconData? icon;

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
              icon ?? (done ? Icons.check_rounded : Icons.circle_outlined),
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
          if (subtitle.isNotEmpty) ...<Widget>[
            const SizedBox(height: 2),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              maxLines: 2,
              style: const TextStyle(
                fontSize: 8.5,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _KeputusanSheet extends StatefulWidget {
  const _KeputusanSheet({required this.approve});

  final bool approve;

  @override
  State<_KeputusanSheet> createState() => _KeputusanSheetState();
}

class _KeputusanSheetState extends State<_KeputusanSheet> {
  final TextEditingController _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _kirim() {
    final String note = _controller.text.trim();
    if (note.isEmpty) {
      setState(() => _error = 'Alasan wajib diisi.');
      return;
    }
    Navigator.of(context).pop(note);
  }

  @override
  Widget build(BuildContext context) {
    final Color warna = widget.approve ? AppColors.success : AppColors.danger;
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            Row(
              children: <Widget>[
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: warna.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    widget.approve
                        ? Icons.check_circle_outline_rounded
                        : Icons.cancel_outlined,
                    color: warna,
                    size: 21,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        widget.approve ? 'Setujui Pengajuan' : 'Tolak Pengajuan',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.approve
                            ? 'Tuliskan alasan persetujuan untuk karyawan.'
                            : 'Tuliskan alasan penolakan untuk karyawan.',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _controller,
              autofocus: true,
              minLines: 3,
              maxLines: 6,
              textCapitalization: TextCapitalization.sentences,
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
              decoration: InputDecoration(
                labelText: 'Alasan',
                hintText: widget.approve
                    ? 'Contoh: Dokumen lengkap dan sesuai ketentuan.'
                    : 'Contoh: Lampiran belum lengkap.',
                alignLabelWithHint: true,
                errorText: _error,
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: <Widget>[
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(50),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text('Batal'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    onPressed: _kirim,
                    icon: Icon(
                      widget.approve
                          ? Icons.check_rounded
                          : Icons.close_rounded,
                      size: 18,
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: warna,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(50),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    label: Text(widget.approve ? 'Setujui' : 'Tolak'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailNotch extends StatelessWidget {
  const _DetailNotch({required this.color, this.right = false});

  final Color color;
  final bool right;

  @override
  Widget build(BuildContext context) {
    return Transform.translate(
      offset: Offset(right ? 10 : -10, 0),
      child: Container(
        width: 16,
        height: 16,
        decoration: BoxDecoration(
          color: AppColors.background,
          shape: BoxShape.circle,
          border: Border.all(color: color),
        ),
      ),
    );
  }
}