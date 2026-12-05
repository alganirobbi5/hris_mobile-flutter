import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import '../models/lampiran_pengumuman.dart';
import '../widgets/lampiran_preview.dart';

import '../services/app_session.dart';
import '../services/hr_ticket_service.dart';
import '../services/karyawan_service.dart';
import '../theme/app_theme.dart';
import '../utils/platform_file_io.dart' as platform_file;
import '../widgets/app_refresh_indicator.dart';
import '../widgets/app_toast.dart';
import '../widgets/glass_app_bar.dart';
import '../widgets/primary_button.dart';
import '../widgets/section_card.dart';
import '../widgets/ticket_attachment_preview.dart';
import '../widgets/riwayat_news_card.dart';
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
  String _kategoriFilter = 'semua';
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

  List<HrTicket> _filteredTickets() {
    final List<HrTicket> visible = _tickets.where((HrTicket t) {
      if (_kategoriFilter == 'semua') return true;
      final String j = (t.adminType.isNotEmpty ? t.adminType : t.type).toLowerCase();
      final bool isSurat = j.contains('surat');
      return _kategoriFilter == 'surat' ? isSurat : !isSurat;
    }).toList();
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
    final List<PlatformFile> picked = await pickTicketFiles();
    if (picked.isEmpty || !mounted) return;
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

  Future<String> _fileToDataUrl(PlatformFile file) async {
    List<int> bytes = file.bytes?.toList() ?? const <int>[];
    final String? safePath = kIsWeb ? null : file.path;
    if (bytes.isEmpty && !kIsWeb && safePath != null && safePath.isNotEmpty) {
      bytes = (await platform_file.readFileBytes(safePath))?.toList() ??
          const <int>[];
    }
    final String mime = HrTicketService.mimeFromExtension(file.extension ?? '');
    return 'data:$mime;base64,${base64Encode(bytes)}';
  }

  Future<void> _openFile(String raw) =>
      LampiranViewer.buka(context, sumber: raw);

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

  Future<void> _openReply(HrTicket ticket) async {
    final Map<String, dynamic>? result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext ctx) => const _ReplySheet(),
    );
    if (result == null) return;
    try {
      final List<PlatformFile> files = (result['files'] as List<dynamic>?)
              ?.whereType<PlatformFile>()
              .toList() ??
          <PlatformFile>[];
      final HrTicketUpload? replyFile =
          files.isEmpty ? null : await toTicketUpload(files.first);
      await HrTicketService.replyAdminTicket(
        id: ticket.id,
        status: result['status'] as String,
        hrReplyNote: result['note'] as String,
        replyFile: replyFile,
        client: widget.httpClient,
      );
      if (files.length > 1) {
        for (final PlatformFile extra in files.skip(1)) {
          await HrTicketService.attachFile(
            ticketId: ticket.id,
            fileName: extra.name,
            mime: HrTicketService.mimeFromExtension(extra.extension ?? ''),
            dataUrl: await _fileToDataUrl(extra),
            client: widget.httpClient,
          );
        }
      }
      if (!mounted) return;
      AppToast.success('Balasan HR terkirim.');
      await _load();
    } catch (e) {
      if (!mounted) return;
      final String msg = e.toString().replaceFirst('Exception: ', '').trim();
      AppToast.error(msg.isEmpty ? 'Gagal mengirim balasan HR.' : msg);
    }
  }

  Future<void> _showIssueSuratForm() async {
    List<KaryawanItem> karyawan = const <KaryawanItem>[];
    try {
      karyawan = await KaryawanService.fetchAll();
    } catch (_) {}
    if (!mounted) return;
    KaryawanItem? selected = karyawan.isNotEmpty ? karyawan.first : null;
    String type = 'Surat Teguran';
    final TextEditingController nomorController = TextEditingController();
    final TextEditingController tanggalController = TextEditingController();
    final TextEditingController alasanController = TextEditingController();
    List<PlatformFile> lampiran = const <PlatformFile>[];
    final List<String> suratTypes = const <String>[
      'Surat Teguran',
      'Surat Peringatan',
      'Surat Keterangan Kerja',
      'Surat Keterangan Aktif Kerja',
    ];
    final bool? dibuat = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext ctx) => Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 20,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
        ),
        child: StatefulBuilder(
          builder: (BuildContext ctx, StateSetter setModalState) {
            return SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const Text(
                    'Terbitkan Surat',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<KaryawanItem>(
                    initialValue: selected,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Karyawan'),
                    items: karyawan
                        .map(
                          (KaryawanItem e) => DropdownMenuItem<KaryawanItem>(
                            value: e,
                            child: Text(
                              e.namaLengkap.isEmpty ? e.username : e.namaLengkap,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (KaryawanItem? v) =>
                        setModalState(() => selected = v),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: type,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Tipe Surat'),
                    items: suratTypes
                        .map(
                          (String v) => DropdownMenuItem<String>(
                            value: v,
                            child: Text(v),
                          ),
                        )
                        .toList(),
                    onChanged: (String? v) {
                      if (v != null) setModalState(() => type = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: nomorController,
                    keyboardType: TextInputType.number,
                    inputFormatters: <TextInputFormatter>[FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(labelText: 'Nomor Surat', hintText: 'Contoh: 001'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: tanggalController,
                    readOnly: true,
                    decoration: const InputDecoration(
                      labelText: 'Tanggal Efektif',
                      hintText: 'Pilih tanggal',
                      suffixIcon: Icon(Icons.calendar_today_outlined, size: 18),
                    ),
                    onTap: () async {
                      final DateTime now = DateTime.now();
                      DateTime initial = now;
                      try { if (tanggalController.text.trim().isNotEmpty) initial = DateTime.parse(tanggalController.text.trim()); } catch (_) {}
                      final DateTime? picked = await showDatePicker(
                        context: ctx,
                        initialDate: initial,
                        firstDate: DateTime(2000),
                        lastDate: DateTime(2100),
                      );
                      if (picked != null) {
                        setModalState(() => tanggalController.text = DateFormat('yyyy-MM-dd').format(picked));
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: alasanController,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      labelText: 'Keterangan / Alasan',
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final List<PlatformFile> picked = await pickTicketFiles();
                      if (picked.isEmpty || !ctx.mounted) return;
                      setModalState(() {
                        lampiran = <PlatformFile>[...lampiran, ...picked];
                      });
                    },
                    icon: const Icon(Icons.attach_file, size: 18),
                    label: const Text('Lampiran File PDF/Dokumen'),
                  ),
                  if (lampiran.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 8),
                    for (int i = 0; i < lampiran.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: TicketAttachmentPreview(
                          file: lampiran[i],
                          onRemove: () => setModalState(
                            () => lampiran = lampiran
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
                  ],
                  const SizedBox(height: 16),
                  PrimaryButton(
                    label: 'Terbitkan',
                    icon: Icons.send_rounded,
                    onPressed: () async {
                      if (selected == null) {
                        AppToast.warning('Pilih karyawan terlebih dahulu.');
                        return;
                      }
                      if (alasanController.text.trim().isEmpty) {
                        AppToast.warning('Keterangan wajib diisi.');
                        return;
                      }
                      final NavigatorState navigator = Navigator.of(ctx);
                      try {
                        final List<HrTicketUpload> uploads =
                            <HrTicketUpload>[];
                        for (final PlatformFile file in lampiran) {
                          uploads.add(await toTicketUpload(file));
                        }
                        await HrTicketService.createTicketWithAttachments(
                          type: type,
                          reason: alasanController.text,
                          attachments: uploads,
                          employeeId: selected!.id,
                          nomorSurat: nomorController.text.trim(),
                          tanggalEfektif: tanggalController.text.trim(),
                          client: widget.httpClient,
                        );
                        if (!mounted) return;
                        AppToast.success('Surat berhasil diterbitkan.');
                        navigator.pop(true);
                      } catch (e) {
                        final String msg = e
                            .toString()
                            .replaceFirst('Exception: ', '')
                            .trim();
                        AppToast.error(msg.isEmpty
                            ? 'Gagal menerbitkan surat. Coba lagi.'
                            : msg);
                      }
                    },
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
    if (dibuat == true) await _load();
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
                const Text(
                  'Riwayat Pengajuan Administrasi',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
              ] else
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: _roleDiketahui
                      ? PrimaryButton(
                          label: 'Terbitkan Surat',
                          icon: Icons.description_rounded,
                          onPressed: _showIssueSuratForm,
                        )
                      : const SizedBox.shrink(),
                ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  ChoiceChip(
                    label: const Text('Tiket HR'),
                    selected: _kategoriFilter == 'tiket',
                    onSelected: (_) => setState(() {
                      _kategoriFilter =
                          _kategoriFilter == 'tiket' ? 'semua' : 'tiket';
                    }),
                  ),
                  ChoiceChip(
                    label: const Text('Surat HR'),
                    selected: _kategoriFilter == 'surat',
                    onSelected: (_) => setState(() {
                      _kategoriFilter =
                          _kategoriFilter == 'surat' ? 'semua' : 'surat';
                    }),
                  ),
                ],
              ),
              const SizedBox(height: 12),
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
                final List<HrTicket> visible = _filteredTickets();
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
                for (final HrTicket ticket in _filteredTickets())
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _AdminTicketCard(
                      ticket: ticket,
                      isHr: _hrMode,
                      onOpenFile: _openFile,
                      onReply: () => _openReply(ticket),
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
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            'Detail Pengajuan Administrasi',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 16),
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
            'Lampirkan Dokumen Pendukung (Opsional)',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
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
            const SizedBox(height: 4),
          ],
          OutlinedButton.icon(
            onPressed: _pickAttachment,
            icon: const Icon(Icons.attach_file, size: 18),
            label: Text(_attachments.isEmpty ? 'Pilih file pendukung' : 'Tambah file lain'),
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

class _AdminTicketCard extends StatelessWidget {
  const _AdminTicketCard({
    required this.ticket,
    required this.isHr,
    required this.onOpenFile,
    required this.onReply,
    required this.onRead,
  });

  final HrTicket ticket;
  final bool isHr;
  final Future<void> Function(String) onOpenFile;
  final VoidCallback onReply;
  final Future<void> Function() onRead;

  @override
  Widget build(BuildContext context) {
    final String group = hrTicketStatusGroup(ticket.status);
    final Color color = _statusColor(group);
    final String jenis = ticket.adminType.isNotEmpty ? ticket.adminType : ticket.type;
    final String judul = ticket.title.isNotEmpty ? ticket.title : ticket.reason;
    final String subtitle = ticket.description.isNotEmpty ? ticket.description : ticket.reason;
    final bool isSuratHr = jenis.toLowerCase().contains('surat');
    final String badgeLabel = (isSuratHr && group == 'read')
        ? 'Dilihat'
        : (hrTicketPipelineLabels[group] ?? ticket.statusLabel);
    List<Widget> bangunLampiran(String sumber, String namaFallback) {
      final String namaDariUrl = sumber.split('?').first.trim().split('/').last;
      final String nama = namaDariUrl.contains('.') ? namaDariUrl : namaFallback;
      return LampiranPengumuman.listFromJsonValue(
        sumber,
        namaFileFallback: nama,
      )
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
    final String prosesStatus = (isSuratHr && group == 'read')
        ? 'Dilihat'
        : switch (group) {
            'approved' || 'completed' => 'Disetujui',
            'rejected' => 'Ditolak',
            _ => badgeLabel,
          };
    final String pendingSubtitle = isSuratHr
        ? 'Belum dilihat oleh ${ticket.employeeName.isNotEmpty ? ticket.employeeName : 'Karyawan'}'
        : 'Menunggu persetujuan HR';
    final String tanggalPengajuan = ticket.createdAt.isNotEmpty
        ? RiwayatDetailScreen.formatDate(ticket.createdAt)
        : (ticket.neededDate.isNotEmpty
            ? RiwayatDetailScreen.formatDate(ticket.neededDate)
            : '-');
    return RiwayatNewsCard(
      category: ticket.number.isEmpty ? 'PENGAJUAN' : ticket.number,
      title: judul.isNotEmpty ? judul : jenis,
      subtitle: subtitle.isEmpty ? jenis : subtitle,
      dateLabel: tanggalPengajuan,
      statusLabel: badgeLabel,
      statusColor: color,
      author: ticket.employeeName.isNotEmpty ? ticket.employeeName : 'HR',
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => RiwayatDetailScreen(
              title: judul.isNotEmpty ? judul : jenis,
              category: ticket.number.isEmpty ? 'PENGAJUAN' : ticket.number,
              dateLabel: tanggalPengajuan,
              statusLabel: badgeLabel,
              statusColor: color,
              showStatusBadge: false,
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
                          if (i != lampiranWidgets.length - 1)
                            const SizedBox(height: 10),
                        ],
                      ],
                    )
                  : null,
              actions: <Widget>[
                if (isHr && !isSuratHr)
                  FilledButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      onReply();
                    },
                    icon: const Icon(Icons.rate_review_outlined, size: 16),
                    label: const Text('Proses / Balas Tiket'),
                  ),
                if (!isHr && isSuratHr && group != 'read')
                  FilledButton.icon(
                    onPressed: () async {
                      Navigator.pop(context);
                      await onRead();
                    },
                    icon: const Icon(Icons.visibility_outlined, size: 16),
                    label: const Text('Read'),
                  ),
              ],
            ),
          ),
        );
      },
      trailing: isHr && !isSuratHr
          ? IconButton(
              padding: EdgeInsets.zero,
              visualDensity: VisualDensity.compact,
              tooltip: 'Proses / Balas',
              icon: const Icon(
                Icons.rate_review_outlined,
                size: 18,
                color: AppColors.textSecondary,
              ),
              onPressed: onReply,
            )
          : (!isHr && isSuratHr && group != 'read'
              ? TextButton.icon(
                  onPressed: () { onRead(); },
                  icon: const Icon(Icons.visibility_outlined, size: 16),
                  label: const Text('Read'),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    visualDensity: VisualDensity.compact,
                  ),
                )
              : null),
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

class _ReplySheet extends StatefulWidget {
  const _ReplySheet();

  @override
  State<_ReplySheet> createState() => _ReplySheetState();
}

class _ReplySheetState extends State<_ReplySheet> {
  final TextEditingController _note = TextEditingController();
  String _status = 'approved';
  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _submit() {
    final String note = _note.text.trim();
    if (_status == 'rejected' && note.isEmpty) {
      AppToast.warning('Alasan wajib diisi jika pengajuan ditolak.');
      return;
    }
    Navigator.pop(
      context,
      <String, dynamic>{
        'status': _status,
        'note': note,
        'files': const <PlatformFile>[],
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final Color activeColor =
        _status == 'rejected' ? AppColors.danger : AppColors.success;
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 12,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Proses Pengajuan HR',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Pilih keputusan dan beri alasan untuk karyawan.',
              style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 18),
            const Text(
              'KEPUTUSAN',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.1,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  child: _decisionOption(
                    value: 'approved',
                    label: 'Disetujui',
                    icon: Icons.check_circle_rounded,
                    color: AppColors.success,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _decisionOption(
                    value: 'rejected',
                    label: 'Ditolak',
                    icon: Icons.cancel_rounded,
                    color: AppColors.danger,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            TextField(
              controller: _note,
              maxLines: 4,
              decoration: InputDecoration(
                labelText: _status == 'rejected'
                    ? 'Alasan Penolakan'
                    : 'Alasan / Catatan HR',
                hintText: 'Tulis alasan untuk karyawan...',
                alignLabelWithHint: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: activeColor, width: 1.4),
                ),
              ),
            ),
            const SizedBox(height: 22),
            Row(
              children: <Widget>[
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text('Batal'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: _submit,
                    style: FilledButton.styleFrom(
                      backgroundColor: activeColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      _status == 'rejected' ? 'Tolak Pengajuan' : 'Setujui Pengajuan',
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _decisionOption({
    required String value,
    required String label,
    required IconData icon,
    required Color color,
  }) {
    final bool selected = _status == value;
    return InkWell(
      onTap: () => setState(() => _status = value),
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.10) : AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? color : AppColors.border,
            width: selected ? 1.6 : 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Icon(icon, size: 18, color: selected ? color : AppColors.textSecondary),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: selected ? color : AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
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











