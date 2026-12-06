
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import '../models/lampiran_pengumuman.dart';
import '../widgets/lampiran_preview.dart';

import '../services/app_session.dart';
import '../services/hr_ticket_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_refresh_indicator.dart';
import '../widgets/app_toast.dart';
import '../widgets/glass_app_bar.dart';
import '../widgets/primary_button.dart';
import '../widgets/section_card.dart';
import '../widgets/ticket_attachment_preview.dart';
import 'riwayat_detail_screen.dart';

typedef HrTicketLoader = Future<List<HrTicket>> Function({
  required bool allScope,
});

class HrTicketScreen extends StatefulWidget {
  const HrTicketScreen({
    super.key,
    this.httpClient,
    this.ticketLoader,
    this.roleLoader,
    this.isHrMode,
  });

  final http.Client? httpClient;
  final HrTicketLoader? ticketLoader;
  final Future<String?> Function()? roleLoader;
  final bool? isHrMode;

  @override
  State<HrTicketScreen> createState() => _HrTicketScreenState();
}

class _HrTicketScreenState extends State<HrTicketScreen> {
  static const List<String> _adminTypes = <String>[
    'Surat Keterangan Kerja',
    'Surat Keterangan Penghasilan / Referensi Bank',
    'Surat Pengantar Administrasi (BPJS / KPR / Visa)',
    'Surat Tugas / Rekomendasi Resmi',
    'Kebutuhan Administrasi Lainnya',
  ];

  final TextEditingController _judulController = TextEditingController();
  final TextEditingController _deskripsiController = TextEditingController();

  List<HrTicket> _tickets = const <HrTicket>[];
  String _adminType = _adminTypes.first;
  DateTime? _neededDate;
  List<PlatformFile> _attachments = <PlatformFile>[];
  bool _isHr = AppSession.isHr;
  bool _roleDiketahui = AppSession.getRole() != null;
  bool _isLoading = true;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.isHrMode != null) {
      _isHr = widget.isHrMode!;
      _roleDiketahui = true;
    }
    _load();
  }

  @override
  void dispose() {
    _judulController.dispose();
    _deskripsiController.dispose();
    super.dispose();
  }

  bool get _hrMode => widget.isHrMode ?? _isHr;

  List<HrTicket> _visibleTickets() {
    final List<HrTicket> visible = List<HrTicket>.from(_tickets);
    int rank(HrTicket t) {
      switch (hrTicketStatusGroup(t.status)) {
        case 'pending':
        case 'reviewed':
          return 0;
        case 'approved':
          return 1;
        case 'completed':
          return 2;
        case 'rejected':
          return 3;
        default:
          return 4;
      }
    }
    visible.sort((HrTicket a, HrTicket b) {
      final int byStatus = rank(a).compareTo(rank(b));
      if (byStatus != 0) return byStatus;
      return b.createdAt.compareTo(a.createdAt);
    });
    return visible;
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final String? role = widget.roleLoader != null
          ? await widget.roleLoader!()
          : await AppSession.resolveRole();
      final bool isHr = widget.isHrMode ?? AppSession.isHrRole(role);
      final List<HrTicket> tickets = widget.ticketLoader != null
          ? await widget.ticketLoader!(allScope: isHr)
          : await HrTicketService.fetchTickets(
              client: widget.httpClient,
              allScope: isHr,
            );
      if (!mounted) return;
      setState(() {
        _isHr = isHr;
        _roleDiketahui = true;
        _tickets = tickets;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Gagal memuat tiket HR';
        _isLoading = false;
      });
    }
  }

  Future<void> _pickAttachment() async {
    final List<PlatformFile> rejected = <PlatformFile>[];
    final List<PlatformFile> picked = await pickTicketFiles(blockVideo: true, rejected: rejected);
    if (!mounted) return;
    if (picked.isEmpty) {
      if (rejected.isNotEmpty) {
        AppToast.warning('File video tidak diperbolehkan. Pilih file lain.');
      }
      return;
    }
    if (rejected.isNotEmpty) {
      AppToast.warning('File video dilewati. File lain tetap ditambahkan.');
    }
    setState(() => _attachments = <PlatformFile>[..._attachments, ...picked]);
  }

  Future<void> _pickNeededDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _neededDate ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) setState(() => _neededDate = picked);
  }

  Future<void> _submit() async {
    if (_judulController.text.trim().isEmpty) {
      AppToast.warning('Judul kebutuhan wajib diisi.');
      return;
    }
    if (_deskripsiController.text.trim().isEmpty) {
      AppToast.warning('Keterangan / detail permintaan wajib diisi.');
      return;
    }
    setState(() => _sending = true);
    try {
      final List<HrTicketUpload> uploads = <HrTicketUpload>[];
      for (final PlatformFile file in _attachments) {
        uploads.add(await toTicketUpload(file));
      }
      await HrTicketService.createTicketWithAttachments(
        type: _adminType,
        reason: _deskripsiController.text,
        attachments: uploads,
        nomorSurat: _judulController.text.trim(),
        tanggalEfektif:
            _neededDate == null ? null : DateFormat('yyyy-MM-dd').format(_neededDate!),
        title: _judulController.text.trim(),
        client: widget.httpClient,
      );
      if (!mounted) return;
      AppToast.success('Pengajuan administrasi terkirim.');
      _judulController.clear();
      _deskripsiController.clear();
      setState(() {
        _neededDate = null;
        _attachments = <PlatformFile>[];
      });
      await _load();
    } catch (e) {
      if (!mounted) return;
      final String msg = e.toString().replaceFirst('Exception: ', '').trim();
      AppToast.error(
        msg.isEmpty || HrTicketService.pesanMenunjukkanSukses(msg)
            ? 'Gagal mengirim pengajuan.'
            : msg,
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _markRead(HrTicket ticket) async {
    try {
      await HrTicketService.markRead(ticket.id, client: widget.httpClient);
      if (!mounted) return;
      AppToast.success('Surat ditandai sudah dilihat.');
      await _load();
    } catch (_) {
      if (!mounted) return;
      AppToast.error('Gagal menandai surat sebagai dilihat.');
    }
  }

  Future<void> _openDecision(HrTicket ticket, String status) async {
    final bool approve = status == 'approved';
    final TextEditingController noteController = TextEditingController();
    final String? note = await showDialog<String>(
      context: context,
      builder: (BuildContext ctx) {
        return AlertDialog(
          title: Text(approve ? 'Setujui Pengajuan' : 'Tolak Pengajuan'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                approve
                    ? 'Pengajuan akan disetujui. Anda dapat menambahkan penjelasan untuk karyawan.'
                    : 'Pengajuan akan ditolak. Anda dapat menambahkan penjelasan untuk karyawan.',
                style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: noteController,
                maxLines: 4,
                decoration: InputDecoration(
                  labelText: 'Penjelasan',
                  alignLabelWithHint: true,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, noteController.text.trim()),
              style: FilledButton.styleFrom(
                backgroundColor: approve ? AppColors.success : AppColors.danger,
                foregroundColor: Colors.white,
              ),
              child: Text(approve ? 'Lanjutkan' : 'Lanjutkan'),
            ),
          ],
        );
      },
    );
    noteController.dispose();
    if (note == null || !mounted) return;

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Konfirmasi Keputusan'),
        content: Text(
          approve
              ? 'Simpan keputusan Setujui untuk pengajuan ini?'
              : 'Simpan keputusan Tolak untuk pengajuan ini?',
        ),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: approve ? AppColors.success : AppColors.danger,
              foregroundColor: Colors.white,
            ),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await HrTicketService.replyAdminTicket(
        id: ticket.id,
        status: status,
        hrReplyNote: note,
        replyFile: null,
        client: widget.httpClient,
      );
      if (!mounted) return;
      AppToast.success(approve ? 'Pengajuan berhasil disetujui.' : 'Pengajuan berhasil ditolak.');
      await _load();
    } catch (e) {
      if (!mounted) return;
      final String msg = e.toString().replaceFirst('Exception: ', '').trim();
      AppToast.error(msg.isEmpty ? 'Gagal menyimpan keputusan.' : msg);
    }
  }

  InputDecoration _dec(String label) => InputDecoration(
        labelText: label,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      );

  @override
  Widget build(BuildContext context) {
    final int menunggu = _tickets
        .where((HrTicket t) => hrTicketStatusGroup(t.status) == 'pending')
        .length;
    final int disetujui = _tickets
        .where((HrTicket t) => hrTicketStatusGroup(t.status) == 'approved')
        .length;
    final int ditolak = _tickets
        .where((HrTicket t) => hrTicketStatusGroup(t.status) == 'rejected')
        .length;

    return Scaffold(
      appBar: GlassAppBar(
        title: Text(_hrMode ? 'Open Tiket HR' : 'Pengajuan Administrasi'),
      ),
      body: SafeArea(
        top: false,
        child: AppRefreshIndicator(
          onRefresh: _load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 110),
            children: <Widget>[
              _buildHeader(),
              const SizedBox(height: 14),
              _StatusSummary(
                menunggu: menunggu,
                disetujui: disetujui,
                ditolak: ditolak,
                totalPengajuan: _tickets.length,
              ),
              const SizedBox(height: 16),
              if (!_hrMode) ...<Widget>[
                _buildFormCard(),
                const SizedBox(height: 18),
              ],
              const Text(
                'Riwayat Pengajuan Administrasi',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              if (_isLoading)
                const SectionCard(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 28),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                )
              else if (_error != null)
                SectionCard(
                  child: Column(
                    children: <Widget>[
                      Text(
                        _error!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      TextButton.icon(
                        onPressed: _load,
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('Coba lagi'),
                      ),
                    ],
                  ),
                )
              else if (() {
                final List<HrTicket> visible = _visibleTickets();
                return visible.isEmpty;
              }())
                const SectionCard(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 28),
                    child: Text(
                      'Belum ada pengajuan administrasi',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                )
              else
                for (final HrTicket ticket in _visibleTickets())
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _AdminTicketCard(
                      ticket: ticket,
                      isHr: _hrMode,
                      onDecision: (String status) => _openDecision(ticket, status),
                      onRead: () => _markRead(ticket),
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: AppColors.primaryGradient,
        borderRadius: BorderRadius.circular(20),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.18),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: <Widget>[
          const Icon(Icons.confirmation_number_rounded,
              size: 30, color: Colors.white),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (!_hrMode && _roleDiketahui)
                  const Text(
                    'Open Tiket HR',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Colors.white70,
                    ),
                  ),
                Text(
                  _hrMode ? 'Open Tiket HR' : 'Pengajuan Administrasi',
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _hrMode
                      ? 'Pantau pengajuan administrasi karyawan dan lampirkan surat balasan.'
                      : 'Ajukan kebutuhan surat & administrasi ke HR serta pantau statusnya.',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: Colors.white70,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFormCard() {
    return SectionCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.edit_note_rounded, color: AppColors.primary),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Detail Pengajuan Administrasi',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Isi kebutuhan administrasi Anda dengan lengkap.',
                      style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          DropdownButtonFormField<String>(
            initialValue: _adminType,
            isExpanded: true,
            decoration: _dec('Jenis Kebutuhan Administrasi'),
            items: _adminTypes
                .map(
                  (String value) => DropdownMenuItem<String>(
                    value: value,
                    child: Text(value, overflow: TextOverflow.ellipsis),
                  ),
                )
                .toList(),
            onChanged: (String? value) {
              if (value != null) setState(() => _adminType = value);
            },
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _judulController,
            decoration: _dec('Judul Kebutuhan'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _deskripsiController,
            maxLines: 3,
            decoration: _dec('Keterangan / Detail Permintaan'),
          ),
          const SizedBox(height: 12),
          InkWell(
            onTap: _pickNeededDate,
            borderRadius: BorderRadius.circular(12),
            child: InputDecorator(
              decoration: _dec('Tanggal Dibutuhkan'),
              child: Row(
                children: <Widget>[
                  const Icon(Icons.event_outlined,
                      size: 18, color: AppColors.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _neededDate == null
                          ? '-'
                          : DateFormat('yyyy-MM-dd').format(_neededDate!),
                      style: TextStyle(
                        fontSize: 13,
                        color: _neededDate == null
                            ? AppColors.textSecondary
                            : AppColors.textPrimary,
                      ),
                    ),
                  ),
                  if (_neededDate != null)
                    IconButton(
                      tooltip: 'Hapus tanggal',
                      icon: const Icon(Icons.close_rounded,
                          size: 16, color: AppColors.danger),
                      onPressed: () => setState(() => _neededDate = null),
                      padding: EdgeInsets.zero,
                      constraints:
                          const BoxConstraints(minWidth: 24, minHeight: 24),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Lampirkan Dokumen Pendukung',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Bisa lampirkan foto, dokumen, atau file lain. File video tidak diperbolehkan.',
            style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary, height: 1.4),
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (_attachments.isNotEmpty) ...<Widget>[
                  for (int i = 0; i < _attachments.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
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
                ],
                InkWell(
                  onTap: _pickAttachment,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: <Widget>[
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.cloud_upload_outlined, color: AppColors.primary),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                _attachments.isEmpty ? 'Pilih File Pendukung' : 'Tambah File Lain',
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _attachments.isEmpty ? 'Ketuk untuk memilih file' : '${_attachments.length} file dipilih',
                                style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.add_circle_outline_rounded, color: AppColors.textSecondary),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          PrimaryButton(
            label: 'Ajukan Kebutuhan Administrasi',
            icon: Icons.send_rounded,
            isLoading: _sending,
            onPressed: _sending ? null : _submit,
          ),
        ],
      ),
    );
  }
}



class _VoucherTicketCard extends StatelessWidget {
  const _VoucherTicketCard({
    required this.ticketNumber,
    required this.jenis,
    required this.title,
    required this.subtitle,
    required this.dateLabel,
    required this.statusLabel,
    required this.color,
    required this.icon,
    required this.onTap,
    this.trailing,
  });

  final String ticketNumber;
  final String jenis;
  final String title;
  final String subtitle;
  final String dateLabel;
  final String statusLabel;
  final Color color;
  final IconData icon;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final Color soft = color.withValues(alpha: 0.10);
    final Color border = color.withValues(alpha: 0.22);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Ink(
          decoration: BoxDecoration(
            color: Colors.white,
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
          child: Column(
            children: <Widget>[
              Container(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: <Color>[soft, Colors.white],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(18)),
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
                      child: Icon(icon, size: 18, color: color),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            ticketNumber.toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.8,
                              color: color,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            jenis,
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
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: color.withValues(alpha: 0.18)),
                      ),
                      child: Text(
                        statusLabel,
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          color: color,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Row(
                  children: <Widget>[
                    _VoucherNotch(color: border),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, constraints) {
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
                    _VoucherNotch(color: border, right: true),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
                              height: 1.25,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            subtitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.textSecondary,
                              height: 1.35,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: <Widget>[
                              Icon(Icons.calendar_today_outlined,
                                  size: 12, color: color.withValues(alpha: 0.85)),
                              const SizedBox(width: 5),
                              Expanded(
                                child: Text(
                                  dateLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (trailing != null) ...<Widget>[
                      const SizedBox(width: 8),
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: trailing!,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VoucherNotch extends StatelessWidget {
  const _VoucherNotch({required this.color, this.right = false});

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
class _AdminTicketCard extends StatelessWidget {
  const _AdminTicketCard({
    required this.ticket,
    required this.isHr,
    required this.onDecision,
    required this.onRead,
  });

  final HrTicket ticket;
  final bool isHr;
  final Future<void> Function(String status) onDecision;
  final Future<void> Function() onRead;

  @override
  Widget build(BuildContext context) {
    final String group = hrTicketStatusGroup(ticket.status);
    final String jenis =
        ticket.adminType.isNotEmpty ? ticket.adminType : ticket.type;
    final String judul = ticket.title.isNotEmpty ? ticket.title : ticket.reason;
    final String subtitle =
        ticket.description.isNotEmpty ? ticket.description : ticket.reason;
    final bool isIncomingFromHr = ticket.createdByRole == 'hr';
    final bool isSuratHr = jenis.toLowerCase().contains('surat') || isIncomingFromHr || ticket.hasReplyFromHr;
    final bool isRead = ticket.isReplyRead;
    final bool canRead = !isHr && ticket.hasReplyFromHr && !ticket.isReplyRead;
    final Color color = isRead
        ? AppColors.primary
        : (canRead ? AppColors.warning : _statusColor(group));
    final String badgeLabel = isRead
        ? 'Sudah Dibaca'
        : (canRead
            ? 'Belum Dibaca'
            : (hrTicketPipelineLabels[group] ?? ticket.statusLabel));

    List<Widget> bangunLampiran(String sumber, String namaFallback) {
      final String namaDariUrl = sumber.split('?').first.trim().split('/').last;
      final String nama = namaDariUrl.contains('.') ? namaDariUrl : namaFallback;
      return LampiranPengumuman.listFromJsonValue(sumber, namaFileFallback: nama)
          .map(
            (LampiranPengumuman item) => LampiranPreview(
              lampiran: item,
              height: 170,
              allowPlayback: true,
              allowOpen: true,
              showShare: true,
              showDownload: true,
              shareText: judul,
            ),
          )
          .toList();
    }

    final List<Widget> lampiranWidgets = <Widget>[
      ...bangunLampiran(ticket.attachmentUrl, 'Lampiran Pemohon'),
      ...bangunLampiran(ticket.replyFileUrl, 'Balasan HR'),
    ];
    final bool showReadStatus = !isHr && ticket.hasReplyFromHr;
    final String prosesStatus = showReadStatus
        ? (isRead ? 'Sudah Dibaca' : 'Belum Dibaca')
        : switch (group) {
            'approved' || 'completed' => 'Disetujui',
            'rejected' => 'Ditolak',
            _ => badgeLabel,
          };
    final String pendingSubtitle = showReadStatus
        ? (isRead
            ? 'Sudah dibaca oleh ${ticket.employeeName.isNotEmpty ? ticket.employeeName : 'Karyawan'}'
            : 'Belum dibaca oleh ${ticket.employeeName.isNotEmpty ? ticket.employeeName : 'Karyawan'}')
        : 'Menunggu persetujuan HR';
    final String tanggalPengajuan = ticket.createdAt.isNotEmpty
        ? RiwayatDetailScreen.formatDate(ticket.createdAt)
        : (ticket.neededDate.isNotEmpty ? RiwayatDetailScreen.formatDate(ticket.neededDate) : '-');

    void openDetail() {
      Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => RiwayatDetailScreen(
            title: judul.isNotEmpty ? judul : jenis,
            category: ticket.number.isEmpty ? 'PENGAJUAN' : ticket.number,
            dateLabel: tanggalPengajuan,
            statusLabel: (!isHr && ticket.hasReplyFromHr) ? (isRead ? 'Sudah Dibaca' : 'Belum Dibaca') : badgeLabel,
            statusColor: color,
            showStatusBadge: true,
            author: ticket.employeeName.isNotEmpty ? ticket.employeeName : 'HR',
            items: <RiwayatDetailItem>[
              RiwayatDetailItem(label: 'Jenis', value: jenis),
              if (ticket.employeeName.isNotEmpty)
                RiwayatDetailItem(label: 'Pemohon', value: ticket.employeeName),
            ],
            processStatus: prosesStatus,
            processReason: ticket.hrReplyNote,
            processSubmissionTime: tanggalPengajuan,
            processLeaderName: 'HR',
            processApproverName: 'HR',
            applicantReason: ticket.reason,
            showApplicantReason: true,
            processPendingSubtitle: pendingSubtitle,
            processReplyTitle: 'BALASAN HR',
            processReplyActor: 'HR',
            attachment: lampiranWidgets.isNotEmpty
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      for (int i = 0; i < lampiranWidgets.length; i++) ...<Widget>[
                        lampiranWidgets[i],
                        if (i != lampiranWidgets.length - 1) const SizedBox(height: 10),
                      ],
                    ],
                  )
                : null,
            actions: <Widget>[
              if (isHr && group == 'pending') ...<Widget>[
                FilledButton.icon(
                  onPressed: () async {
                    Navigator.pop(context);
                    await onDecision('approved');
                  },
                  icon: const Icon(Icons.check_circle_outline, size: 16),
                  style: FilledButton.styleFrom(backgroundColor: AppColors.success, foregroundColor: Colors.white),
                  label: const Text('Setujui'),
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    Navigator.pop(context);
                    await onDecision('rejected');
                  },
                  icon: const Icon(Icons.cancel_outlined, size: 16),
                  style: OutlinedButton.styleFrom(foregroundColor: AppColors.danger, side: const BorderSide(color: AppColors.danger)),
                  label: const Text('Tolak'),
                ),
              ],
              if (canRead)
                FilledButton.icon(
                  onPressed: () async {
                    await onRead();
                  },
                  icon: const Icon(Icons.mark_email_read_outlined, size: 16),
                  label: const Text('Read'),
                )
              else if (!isHr && ticket.hasReplyFromHr && isRead)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(Icons.check_circle_outline, size: 16, color: AppColors.primary),
                      SizedBox(width: 8),
                      Text('Sudah Dibaca', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.primary)),
                    ],
                  ),
                ),
            ],
          ),
        ),
      );
    }

    return _VoucherTicketCard(
      ticketNumber: ticket.number.isEmpty ? 'PENGAJUAN' : ticket.number,
      jenis: jenis,
      title: judul.isNotEmpty ? judul : jenis,
      subtitle: subtitle.isEmpty ? jenis : subtitle,
      dateLabel: tanggalPengajuan,
      statusLabel: badgeLabel,
      color: color,
      icon: isSuratHr ? Icons.mark_email_unread_outlined : Icons.confirmation_number_outlined,
      onTap: openDetail,
      trailing: isHr && group == 'pending'
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                IconButton(
                  padding: EdgeInsets.zero,
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Setujui',
                  icon: const Icon(Icons.check_circle_outline, size: 18, color: AppColors.success),
                  onPressed: () => onDecision('approved'),
                ),
                IconButton(
                  padding: EdgeInsets.zero,
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Tolak',
                  icon: const Icon(Icons.cancel_outlined, size: 18, color: AppColors.danger),
                  onPressed: () => onDecision('rejected'),
                ),
              ],
            )
          : (canRead
              ? TextButton.icon(
                  onPressed: () async {
                    await onRead();
                  },
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: const Icon(Icons.mark_email_read_outlined, size: 14),
                  label: const Text('Read', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                )
              : (isRead
                  ? const Icon(Icons.verified_rounded, size: 18, color: AppColors.primary)
                  : null)),
    );
  }

  static Color _statusColor(String status) {
    switch (status.trim().toLowerCase()) {
      case 'approved':
      case 'completed':
        return AppColors.success;
      case 'rejected':
        return AppColors.danger;
      case 'in_progress':
        return AppColors.warning;
      case 'read':
      case 'attached':
        return AppColors.blue;
      default:
        return AppColors.pending;
    }
  }
}

class _StatusSummary extends StatelessWidget {
  const _StatusSummary({
    required this.menunggu,
    required this.disetujui,
    required this.ditolak,
    required this.totalPengajuan,
  });

  final int menunggu;
  final int disetujui;
  final int ditolak;
  final int totalPengajuan;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              const Text(
                'Status Pengajuan',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.pending.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: AppColors.pending.withValues(alpha: 0.45),
                  ),
                ),
                child: Text(
                  'Total: $totalPengajuan',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: _StatusCount(
                  label: 'Menunggu',
                  count: menunggu,
                  color: AppColors.pending,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _StatusCount(
                  label: 'Disetujui',
                  count: disetujui,
                  color: AppColors.success,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _StatusCount(
                  label: 'Ditolak',
                  count: ditolak,
                  color: AppColors.danger,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatusCount extends StatelessWidget {
  const _StatusCount({
    required this.label,
    required this.count,
    required this.color,
  });

  final String label;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            count.toString(),
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}














