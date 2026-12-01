import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../services/app_session.dart';
import '../services/hr_ticket_service.dart';
import '../services/karyawan_service.dart';
import '../services/pengajuan_kategori_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_refresh_indicator.dart';
import '../widgets/app_toast.dart';
import '../widgets/glass_app_bar.dart';
import '../widgets/primary_button.dart';
import '../widgets/section_card.dart';
import '../widgets/status_badge.dart';
import '../widgets/ticket_attachment_preview.dart';
import 'hr_ticket_detail_screen.dart';

typedef HrTicketLoader = Future<List<HrTicket>> Function({
  required bool allScope,
});

class HrTicketScreen extends StatefulWidget {
  const HrTicketScreen({
    super.key,
    this.httpClient,
    this.ticketLoader,
    this.roleLoader,
  });

  final http.Client? httpClient;
  final HrTicketLoader? ticketLoader;
  final Future<String?> Function()? roleLoader;

  @override
  State<HrTicketScreen> createState() => _HrTicketScreenState();
}

class _HrTicketScreenState extends State<HrTicketScreen> {
  final TextEditingController _reasonController = TextEditingController();
  List<HrTicket> _tickets = const <HrTicket>[];
  bool _isHr = AppSession.isHr;
  bool _roleDiketahui = AppSession.getRole() != null;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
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
      final bool isHr = AppSession.isHrRole(role);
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

  Future<void> _showCreateForm() async {
    _reasonController.clear();
    final List<String> tipeRequest = await PengajuanKategoriService.requestTypes();
    if (!mounted) return;
    String type = tipeRequest.first;
    List<PlatformFile> lampiran = const <PlatformFile>[];
    final bool? dibuat = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext context) => Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 20,
          bottom: MediaQuery.of(context).viewInsets.bottom + 24,
        ),
        child: StatefulBuilder(
          builder: (BuildContext context, StateSetter setModalState) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const Text(
                  'Buat Tiket Baru',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  initialValue: type,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Tipe Request',
                    prefixIcon: Icon(Icons.category_outlined),
                  ),
                  items: tipeRequest
                      .map(
                        (String value) => DropdownMenuItem<String>(
                          value: value,
                          child: Text(value, overflow: TextOverflow.ellipsis),
                        ),
                      )
                      .toList(),
                  onChanged: (String? value) {
                    if (value != null) setModalState(() => type = value);
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _reasonController,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Alasan / Keterangan Pengajuan',
                    alignLabelWithHint: true,
                    prefixIcon: Icon(Icons.notes_rounded),
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () async {
                    final List<PlatformFile> picked = await pickTicketFiles();
                    if (picked.isEmpty || !context.mounted) return;
                    setModalState(() {
                      lampiran = <PlatformFile>[...lampiran, ...picked];
                    });
                  },
                  icon: const Icon(Icons.attach_file, size: 18),
                  label: const Text('Lampirkan File / Foto / Video'),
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
                              .where((MapEntry<int, PlatformFile> e) => e.key != i)
                              .map((MapEntry<int, PlatformFile> e) => e.value)
                              .toList(),
                        ),
                      ),
                    ),
                ],
                const SizedBox(height: 16),
                PrimaryButton(
                  label: 'Kirim Tiket',
                  icon: Icons.send_rounded,
                  onPressed: () async {
                    if (_reasonController.text.trim().isEmpty) {
                      AppToast.warning('Alasan pengajuan wajib diisi.');
                      return;
                    }
                    final NavigatorState navigator = Navigator.of(context);
                    try {
                      final List<HrTicketUpload> uploads = <HrTicketUpload>[];
                      for (final PlatformFile file in lampiran) {
                        uploads.add(await toTicketUpload(file));
                      }
                      await HrTicketService.createTicketWithAttachments(
                        type: type,
                        reason: _reasonController.text,
                        attachments: uploads,
                        client: widget.httpClient,
                      );
                      if (!mounted) return;
                      AppToast.success('Tiket berhasil dibuat.');
                      navigator.pop(true);
                    } catch (e) {
                      final String msg = e.toString().replaceFirst('Exception: ', '').trim();
                      AppToast.error(msg.isEmpty ? 'Gagal membuat tiket. Coba lagi.' : msg);
                    }
                  },
                ),
              ],
            );
          },
        ),
      ),
    );
    if (dibuat == true) await _load();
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
      builder: (BuildContext context) => Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 20,
          bottom: MediaQuery.of(context).viewInsets.bottom + 24,
        ),
        child: StatefulBuilder(
          builder: (BuildContext context, StateSetter setModalState) {
            return Column(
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
                  decoration: const InputDecoration(
                    labelText: 'Karyawan',
                    prefixIcon: Icon(Icons.person_outline_rounded),
                  ),
                  items: karyawan
                      .map(
                        (KaryawanItem e) => DropdownMenuItem<KaryawanItem>(
                          value: e,
                          child: Text(e.namaLengkap.isEmpty ? e.username : e.namaLengkap),
                        ),
                      )
                      .toList(),
                  onChanged: (KaryawanItem? v) => setModalState(() => selected = v),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: type,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Tipe Surat',
                    prefixIcon: Icon(Icons.category_outlined),
                  ),
                  items: suratTypes
                      .map((String v) => DropdownMenuItem<String>(value: v, child: Text(v)))
                      .toList(),
                  onChanged: (String? v) {
                    if (v != null) setModalState(() => type = v);
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nomorController,
                  decoration: const InputDecoration(
                    labelText: 'Nomor Surat',
                    prefixIcon: Icon(Icons.tag_rounded),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: tanggalController,
                  decoration: const InputDecoration(
                    labelText: 'Tanggal Efektif',
                    hintText: 'YYYY-MM-DD',
                    prefixIcon: Icon(Icons.event_rounded),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: alasanController,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Keterangan / Alasan',
                    alignLabelWithHint: true,
                    prefixIcon: Icon(Icons.notes_rounded),
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () async {
                    final List<PlatformFile> picked = await pickTicketFiles();
                    if (picked.isEmpty || !context.mounted) return;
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
                              .where((MapEntry<int, PlatformFile> e) => e.key != i)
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
                    final NavigatorState navigator = Navigator.of(context);
                    try {
                      final List<HrTicketUpload> uploads = <HrTicketUpload>[];
                      for (final PlatformFile file in lampiran) {
                        uploads.add(await toTicketUpload(file));
                      }
                      await HrTicketService.createTicketWithAttachments(
                        type: type,
                        reason: alasanController.text,
                        attachments: uploads,
                        employeeId: selected!.id,
                        nomorSurat: nomorController.text,
                        tanggalEfektif: tanggalController.text,
                      );
                      if (!mounted) return;
                      AppToast.success('Surat berhasil diterbitkan.');
                      navigator.pop(true);
                    } catch (e) {
                      final String msg = e.toString().replaceFirst('Exception: ', '').trim();
                      AppToast.error(msg.isEmpty ? 'Gagal menerbitkan surat. Coba lagi.' : msg);
                    }
                  },
                ),
              ],
            );
          },
        ),
      ),
    );
    if (dibuat == true) await _load();
  }

  Future<void> _bukaDetail(HrTicket ticket) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => HrTicketDetailScreen(
          ticket: ticket,
          isHr: _isHr,
          httpClient: widget.httpClient,
        ),
      ),
    );
    if (!mounted) return;
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: GlassAppBar(title: const Text('Tiket HR')),
      body: SafeArea(
        top: false,
        child: AppRefreshIndicator(
          onRefresh: _load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 110),
            children: <Widget>[
              Container(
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
                          Text(
                            !_roleDiketahui
                                ? 'Tiket HR'
                                : _isHr
                                    ? 'Tiket Karyawan'
                                    : 'Open Tiket HR',
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Ajukan kebutuhan administrasi dan pantau prosesnya bersama HR.',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: Colors.white70,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              if (_roleDiketahui && !_isHr)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: PrimaryButton(
                    label: 'Buat Tiket Baru',
                    icon: Icons.add_rounded,
                    onPressed: _showCreateForm,
                  ),
                ),
              if (_roleDiketahui && _isHr)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: PrimaryButton(
                    label: 'Terbitkan Surat',
                    icon: Icons.description_rounded,
                    onPressed: _showIssueSuratForm,
                  ),
                ),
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
              else if (_tickets.isEmpty)
                const SectionCard(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 28),
                    child: Text(
                      'Belum ada tiket HR',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                )
              else
                for (final HrTicket ticket in _tickets)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _TicketCard(
                      ticket: ticket,
                      onTap: () => _bukaDetail(ticket),
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TicketCard extends StatelessWidget {
  const _TicketCard({required this.ticket, required this.onTap});

  final HrTicket ticket;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color color = _statusColor(ticket.status);
    return SectionCard(
      padding: const EdgeInsets.all(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    ticket.number,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                StatusBadge(label: ticket.statusLabel, color: color),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              ticket.type,
              style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            if (ticket.employeeName.isNotEmpty) ...<Widget>[
              const SizedBox(height: 4),
              Text(
                ticket.employeeName,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
            if (ticket.reason.isNotEmpty) ...<Widget>[
              const SizedBox(height: 6),
              Text(
                ticket.reason,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  static Color _statusColor(String status) {
    switch (status) {
      case 'completed':
        return AppColors.success;
      case 'attached':
        return AppColors.blue;
      case 'in_progress':
        return AppColors.warning;
      default:
        return AppColors.pending;
    }
  }
}
