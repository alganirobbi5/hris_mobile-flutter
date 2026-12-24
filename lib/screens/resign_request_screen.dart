import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../services/resign_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_motion.dart';
import '../widgets/app_text_field.dart';
import '../widgets/app_toast.dart';
import '../widgets/glass_app_bar.dart';
import '../widgets/lampiran_preview.dart';
import '../widgets/primary_button.dart';
import '../widgets/section_card.dart';

/// Halaman karyawan untuk mengajukan resign dan memantau statusnya.
class ResignRequestScreen extends StatefulWidget {
  const ResignRequestScreen({super.key});

  @override
  State<ResignRequestScreen> createState() => _ResignRequestScreenState();
}

class _ResignRequestScreenState extends State<ResignRequestScreen> {
  static const List<String> _allowedExtensions = <String>[
    'jpg',
    'jpeg',
    'png',
    'webp',
    'pdf',
  ];

  final TextEditingController _reasonController = TextEditingController();
  final TextEditingController _tanggalMulaiController = TextEditingController();
  final TextEditingController _tanggalAkhirController = TextEditingController();

  bool _isLoading = true;
  bool _isSubmitting = false;
  String? _error;
  List<ResignRequest> _items = const <ResignRequest>[];
  DateTime? _tanggalMulai;
  DateTime? _tanggalAkhir;
  PlatformFile? _lampiran;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  @override
  void dispose() {
    _reasonController.dispose();
    _tanggalMulaiController.dispose();
    _tanggalAkhirController.dispose();
    super.dispose();
  }

  Future<void> _fetch() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final ResignListResult result = await ResignService.fetch(onlyMine: true);
      if (!mounted) return;
      setState(() {
        _items = result.items;
        _isLoading = false;
      });
    } on ResignServiceException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Gagal terhubung ke server';
        _isLoading = false;
      });
    }
  }

  ResignRequest? get _pending {
    for (final ResignRequest item in _items) {
      if (item.isPending) return item;
    }
    return null;
  }

  String _formatTanggal(DateTime date) {
    return '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  Future<void> _pickTanggal({required bool mulai}) async {
    final DateTime now = DateTime.now();
    final DateTime awal = _tanggalMulai ?? now;
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: (mulai ? _tanggalMulai : _tanggalAkhir) ?? awal,
      firstDate: now,
      lastDate: DateTime(now.year + 3),
    );
    if (picked == null) return;
    setState(() {
      if (mulai) {
        _tanggalMulai = picked;
        _tanggalMulaiController.text = _formatTanggal(picked);
        if (_tanggalAkhir != null && _tanggalAkhir!.isBefore(picked)) {
          _tanggalAkhir = null;
          _tanggalAkhirController.clear();
        }
      } else {
        _tanggalAkhir = picked;
        _tanggalAkhirController.text = _formatTanggal(picked);
      }
    });
  }

  Future<void> _pilihLampiran() async {
    try {
      final FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: _allowedExtensions,
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;
      final PlatformFile file = result.files.first;
      final String ext = file.name.contains('.')
          ? file.name.split('.').last.toLowerCase()
          : '';
      if (!_allowedExtensions.contains(ext)) {
        AppToast.error('Lampiran hanya boleh berupa foto atau PDF.');
        return;
      }
      setState(() => _lampiran = file);
    } catch (_) {
      AppToast.error('Gagal membuka pemilih file.');
    }
  }

  Future<void> _ajukan() async {
    final String alasan = _reasonController.text.trim();
    if (alasan.length < 5) {
      AppToast.warning('Alasan resign wajib diisi (minimal 5 karakter)');
      return;
    }
    if (_tanggalMulai == null || _tanggalAkhir == null) {
      AppToast.warning('Pilih periode resign terlebih dahulu');
      return;
    }
    if (_tanggalAkhir!.isBefore(_tanggalMulai!)) {
      AppToast.warning('Tanggal akhir tidak boleh sebelum tanggal mulai');
      return;
    }
    final bool? yakin = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Kirim Pengajuan Resign?'),
        content: const Text(
          'Pengajuan akan dikirim ke Head/Atasan Divisi untuk disetujui, lalu diproses HR. '
          'Kamu masih bisa membatalkannya selama belum diproses.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Kirim'),
          ),
        ],
      ),
    );
    if (yakin != true || !mounted) return;

    setState(() => _isSubmitting = true);
    try {
      await ResignService.create(
        reason: alasan,
        resignStartDate: _formatTanggal(_tanggalMulai!),
        resignDate: _formatTanggal(_tanggalAkhir!),
        attachmentBytes: _lampiran?.bytes,
        attachmentName: _lampiran?.name ?? '',
      );
      if (!mounted) return;
      AppToast.success('Pengajuan resign berhasil dikirim');
      _reasonController.clear();
      _tanggalMulaiController.clear();
      _tanggalAkhirController.clear();
      setState(() {
        _tanggalMulai = null;
        _tanggalAkhir = null;
        _lampiran = null;
      });
      await _fetch();
    } on ResignServiceException catch (e) {
      if (mounted) AppToast.error(e.message);
    } catch (_) {
      if (mounted) AppToast.error('Gagal terhubung ke server');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _batalkan(ResignRequest item) async {
    final bool? yakin = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Batalkan Pengajuan?'),
        content: const Text('Pengajuan resign yang dikirim akan ditarik kembali.'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Tidak'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Batalkan'),
          ),
        ],
      ),
    );
    if (yakin != true || !mounted) return;
    try {
      await ResignService.cancel(item.id);
      if (!mounted) return;
      AppToast.success('Pengajuan resign dibatalkan');
      await _fetch();
    } on ResignServiceException catch (e) {
      if (mounted) AppToast.error(e.message);
    } catch (_) {
      if (mounted) AppToast.error('Gagal terhubung ke server');
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'approved':
        return AppColors.success;
      case 'rejected':
        return AppColors.danger;
      case 'cancelled':
        return AppColors.textSecondary;
      default:
        return AppColors.pending;
    }
  }

  Widget _buildStatusCard(ResignRequest item) {
    final Color color = _statusColor(item.status);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SectionCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    item.namaTampil,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    item.statusLabel,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: color,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Periode resign: ${item.periodeLabel}',
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
            if (item.hasAttachment) ...<Widget>[
              const SizedBox(height: 6),
              InkWell(
                onTap: () => LampiranViewer.buka(
                  context,
                  sumber: item.attachmentUrl,
                  namaFile: item.attachmentLabel,
                ),
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: <Widget>[
                      const Icon(
                        Icons.attach_file_rounded,
                        size: 15,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          item.attachmentLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                      const Icon(
                        Icons.open_in_new_rounded,
                        size: 14,
                        color: AppColors.primary,
                      ),
                    ],
                  ),
                ),
              ),
            ],
            if (item.reason.isNotEmpty) ...<Widget>[
              const SizedBox(height: 4),
              Text(
                'Alasan: ${item.reason}',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
            if (item.leaderNote.isNotEmpty) ...<Widget>[
              const SizedBox(height: 4),
              Text(
                'Catatan Head/Atasan Divisi: ${item.leaderNote}',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
            if (item.reviewNote.isNotEmpty) ...<Widget>[
              const SizedBox(height: 4),
              Text(
                'Catatan HR: ${item.reviewNote}',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
            if (item.isPending) ...<Widget>[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => _batalkan(item),
                  icon: const Icon(Icons.close_rounded, size: 17),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.danger,
                    side: const BorderSide(color: AppColors.danger),
                  ),
                  label: const Text('Batalkan Pengajuan'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.danger),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _fetch,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Coba lagi'),
              ),
            ],
          ),
        ),
      );
    }

    final ResignRequest? pending = _pending;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      children: <Widget>[
        if (pending != null) ...<Widget>[
          const Text(
            'PENGAJUAN AKTIF',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 10),
          _buildStatusCard(pending),
          const SizedBox(height: 8),
        ] else ...<Widget>[
          const Text(
            'AJUKAN RESIGN',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 10),
          FadeSlideIn(
            child: SectionCard(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  AppTextField(
                    label: 'Alasan Resign',
                    hint: 'Contoh: pindah domisili / alasan pribadi',
                    controller: _reasonController,
                    maxLines: 4,
                    prefixIcon: Icons.edit_note_rounded,
                  ),
                  const SizedBox(height: 14),
                  AppTextField(
                    label: 'Tanggal Mulai Resign',
                    hint: 'Awal periode notice',
                    controller: _tanggalMulaiController,
                    prefixIcon: Icons.event_available_outlined,
                    readOnly: true,
                    onTap: () => _pickTanggal(mulai: true),
                  ),
                  const SizedBox(height: 14),
                  AppTextField(
                    label: 'Tanggal Akhir Resign',
                    hint: 'Tanggal efektif resign',
                    controller: _tanggalAkhirController,
                    prefixIcon: Icons.event_outlined,
                    readOnly: true,
                    onTap: () => _pickTanggal(mulai: false),
                  ),
                  const SizedBox(height: 14),
                  InkWell(
                    onTap: _pilihLampiran,
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 13,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.field,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: _lampiran == null
                              ? Colors.transparent
                              : AppColors.primary.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Row(
                        children: <Widget>[
                          const Icon(
                            Icons.attach_file_rounded,
                            size: 19,
                            color: AppColors.textSecondary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                const Text(
                                  'Surat Resign (opsional)',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _lampiran == null
                                      ? 'Foto atau PDF surat yang sudah ditandatangani Head/Atasan Divisi'
                                      : _lampiran!.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: _lampiran == null
                                        ? AppColors.textSecondary
                                        : AppColors.primary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (_lampiran == null)
                            const Icon(
                              Icons.upload_file_rounded,
                              color: AppColors.textSecondary,
                            )
                          else
                            IconButton(
                              onPressed: () =>
                                  setState(() => _lampiran = null),
                              icon: const Icon(Icons.close_rounded, size: 18),
                              color: AppColors.danger,
                              tooltip: 'Hapus lampiran',
                              visualDensity: VisualDensity.compact,
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  PrimaryButton(
                    label: 'Kirim Pengajuan Resign',
                    icon: Icons.send_rounded,
                    isLoading: _isSubmitting,
                    onPressed: _ajukan,
                  ),
                ],
              ),
            ),
          ),
        ],
        if (_items.isNotEmpty) ...<Widget>[
          const SizedBox(height: 20),
          const Text(
            'RIWAYAT PENGAJUAN',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 10),
          for (final ResignRequest item in _items)
            if (!item.isPending) _buildStatusCard(item),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const GlassAppBar(title: Text('Pengajuan Resign')),
      body: SafeArea(top: false, child: _buildBody()),
    );
  }
}
