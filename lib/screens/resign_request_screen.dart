import 'package:flutter/material.dart';

import '../services/resign_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_motion.dart';
import '../widgets/app_text_field.dart';
import '../widgets/app_toast.dart';
import '../widgets/glass_app_bar.dart';
import '../widgets/primary_button.dart';
import '../widgets/section_card.dart';

/// Halaman karyawan untuk mengajukan resign dan memantau statusnya.
class ResignRequestScreen extends StatefulWidget {
  const ResignRequestScreen({super.key});

  @override
  State<ResignRequestScreen> createState() => _ResignRequestScreenState();
}

class _ResignRequestScreenState extends State<ResignRequestScreen> {
  final TextEditingController _reasonController = TextEditingController();
  final TextEditingController _tanggalController = TextEditingController();

  bool _isLoading = true;
  bool _isSubmitting = false;
  String? _error;
  List<ResignRequest> _items = const <ResignRequest>[];
  DateTime? _tanggalResign;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  @override
  void dispose() {
    _reasonController.dispose();
    _tanggalController.dispose();
    super.dispose();
  }

  Future<void> _fetch() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final ResignListResult result = await ResignService.fetch();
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

  Future<void> _pickTanggal() async {
    final DateTime now = DateTime.now();
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _tanggalResign ?? now,
      firstDate: now,
      lastDate: DateTime(now.year + 3),
    );
    if (picked == null) return;
    setState(() {
      _tanggalResign = picked;
      _tanggalController.text = _formatTanggal(picked);
    });
  }

  Future<void> _ajukan() async {
    final String alasan = _reasonController.text.trim();
    if (alasan.length < 5) {
      AppToast.warning('Alasan resign wajib diisi (minimal 5 karakter)');
      return;
    }
    if (_tanggalResign == null) {
      AppToast.warning('Pilih tanggal resign terlebih dahulu');
      return;
    }
    final bool? yakin = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Kirim Pengajuan Resign?'),
        content: const Text(
          'Pengajuan akan dikirim ke HR untuk diproses. Kamu masih bisa membatalkannya selama belum diproses.',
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
        resignDate: _formatTanggal(_tanggalResign!),
      );
      if (!mounted) return;
      AppToast.success('Pengajuan resign berhasil dikirim');
      _reasonController.clear();
      _tanggalController.clear();
      setState(() => _tanggalResign = null);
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
              'Tanggal resign: ${item.resignDate.isEmpty ? '-' : item.resignDate}',
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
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
                    label: 'Tanggal Resign',
                    hint: 'Pilih tanggal',
                    controller: _tanggalController,
                    prefixIcon: Icons.event_outlined,
                    readOnly: true,
                    onTap: _pickTanggal,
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
