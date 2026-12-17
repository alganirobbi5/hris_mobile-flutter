import 'dart:async';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../models/lampiran_pengumuman.dart';
import '../widgets/lampiran_preview.dart';

import '../services/hr_ticket_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_refresh_indicator.dart';
import '../widgets/app_toast.dart';
import '../widgets/glass_app_bar.dart';
import '../widgets/section_card.dart';

typedef HrTicketDetailLoader = Future<HrTicketDetail> Function(int ticketId);
typedef HrTicketDecisionUpdater = Future<void> Function(
  int id,
  String status,
  String note,
);

class HrTicketDetailScreen extends StatefulWidget {
  const HrTicketDetailScreen({
    super.key,
    required this.ticket,
    this.isHr = false,
    this.httpClient,
    this.detailLoader,
    this.decisionUpdater,
    this.pollInterval = const Duration(seconds: 6),
  });

  final HrTicket ticket;
  final bool isHr;
  final http.Client? httpClient;
  final HrTicketDetailLoader? detailLoader;
  final HrTicketDecisionUpdater? decisionUpdater;
  final Duration? pollInterval;

  @override
  State<HrTicketDetailScreen> createState() => _HrTicketDetailScreenState();
}

class _HrTicketDetailScreenState extends State<HrTicketDetailScreen> {
  late HrTicket _ticket;
  List<HrTicketAttachment> _attachments = const <HrTicketAttachment>[];
  Timer? _pollingTimer;
  bool _isClosing = false;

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
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!mounted) return;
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
        if (detail.attachments.isNotEmpty) {
          _attachments = detail.attachments;
        } else if (_attachments.isEmpty) {
          _attachments = widget.ticket.attachments;
        }
      });
    } catch (_) {
      // Data lama tetap ditampilkan bila sinkronisasi gagal.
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
      // Langsung perbarui tampilan dari hasil aksi HR, lalu sinkronkan ulang
      // dengan server di belakang layar.
      setState(() => _ticket = _ticket.copyWith(status: status));
      AppToast.success(approve ? 'Pengajuan berhasil disetujui.' : 'Pengajuan berhasil ditolak.');
      await _load(silent: true);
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

  Future<void> _tutupTiket() async {
    final bool? yakin = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Tutup Tiket?'),
        content: const Text(
          'Tiket yang sudah ditutup tidak bisa dibuka kembali dan chat akan terkunci.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
    if (yakin != true || !mounted) return;

    setState(() => _isClosing = true);
    try {
      await HrTicketService.closeTicket(_ticket.id, client: widget.httpClient);
      if (!mounted) return;
      setState(() {
        _ticket = _ticket.copyWith(
          status: 'locked',
          closedAt: DateTime.now().toIso8601String(),
        );
      });
      AppToast.success('Tiket berhasil ditutup.');
      await _load(silent: true);
    } catch (e) {
      if (!mounted) return;
      AppToast.error(
        HrTicketService.pesanAman(
          e.toString().replaceFirst('Exception: ', ''),
          fallback: 'Gagal menutup tiket.',
        ),
      );
    } finally {
      if (mounted) setState(() => _isClosing = false);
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
            ],
          ),
        ),
      ),
    );
  }
  Color get _statusColor {
    switch (hrTicketStatusGroup(_ticket.status)) {
      case 'approved':
        return AppColors.success;
      case 'rejected':
        return AppColors.danger;
      case 'locked':
        return AppColors.textSecondary;
      default:
        return AppColors.pending;
    }
  }

  Widget _buildPipeline() {
    final int current = _ticket.stageIndex.clamp(0, 2);
    final Color warna = _statusColor;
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
                color: i <= current ? warna : AppColors.border,
              ),
            ),
          _PipelineStep(
            label: labels[i],
            subtitle: subtitles[i],
            done: i <= current,
            active: i == current,
            color: warna,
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
          if (!_isClosing &&
              hrTicketStatusGroup(_ticket.status) == 'approved') ...<Widget>[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _tutupTiket,
              icon: const Icon(Icons.lock_outline_rounded, size: 18),
              label: const Text('Tutup Tiket'),
            ),
          ],
          if (_isClosing) const SizedBox(height: 10),
          if (_isClosing)
            const Center(
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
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

}

class _PipelineStep extends StatelessWidget {
  const _PipelineStep({
    required this.label,
    required this.done,
    required this.active,
    required this.color,
    this.subtitle = '',
    this.icon,
  });

  final String label;
  final bool done;
  final bool active;
  final Color color;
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
              color: done ? color : AppColors.field,
              border: Border.all(
                color: done ? color : AppColors.border,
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
              color: done ? color : AppColors.textSecondary,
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