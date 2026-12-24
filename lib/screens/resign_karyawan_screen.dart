import 'package:flutter/material.dart';

import '../services/karyawan_service.dart';
import '../services/resign_service.dart';
import '../theme/app_theme.dart';
import '../widgets/animated_empty_state.dart';
import '../widgets/app_toast.dart';
import '../widgets/glass_app_bar.dart';
import '../widgets/lampiran_preview.dart';
import '../widgets/section_card.dart';
import 'tambah_resign_screen.dart';

/// Halaman HR untuk memantau log pengajuan resign dan mengelola karyawan
/// yang sudah resign.
class ResignKaryawanScreen extends StatefulWidget {
  const ResignKaryawanScreen({super.key});

  @override
  State<ResignKaryawanScreen> createState() => _ResignKaryawanScreenState();
}

class _ResignKaryawanScreenState extends State<ResignKaryawanScreen> {
  bool _isLoadingLogs = true;
  bool _isLoadingKaryawan = true;
  String? _errorLogs;
  String? _errorKaryawan;
  List<ResignRequest> _logs = const <ResignRequest>[];
  List<KaryawanItem> _resigned = const <KaryawanItem>[];
  int? _processingId;

  @override
  void initState() {
    super.initState();
    _fetchLogs();
    _fetchKaryawan();
  }

  Future<void> _fetchLogs() async {
    if (!mounted) return;
    setState(() {
      _isLoadingLogs = true;
      _errorLogs = null;
    });
    try {
      final ResignListResult result = await ResignService.fetch();
      if (!mounted) return;
      setState(() {
        _logs = result.items;
        _isLoadingLogs = false;
      });
    } on ResignServiceException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorLogs = e.message;
        _isLoadingLogs = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorLogs = 'Gagal terhubung ke server';
        _isLoadingLogs = false;
      });
    }
  }

  Future<void> _fetchKaryawan() async {
    if (!mounted) return;
    setState(() {
      _isLoadingKaryawan = true;
      _errorKaryawan = null;
    });
    try {
      final List<KaryawanItem> hasil = await KaryawanService.fetchAll();
      if (!mounted) return;
      setState(() {
        _resigned = hasil
            .where((KaryawanItem item) => !item.statusAktif)
            .toList();
        _isLoadingKaryawan = false;
      });
    } on KaryawanServiceException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorKaryawan = e.message;
        _isLoadingKaryawan = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorKaryawan = 'Gagal terhubung ke server';
        _isLoadingKaryawan = false;
      });
    }
  }

  Future<void> _fetchSemua() async {
    await Future.wait<void>(<Future<void>>[_fetchLogs(), _fetchKaryawan()]);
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

  String _statusLabel(String status) {
    switch (status) {
      case 'pending_leader':
        return 'Menunggu Head/Atasan Divisi';
      case 'approved':
        return 'Disetujui';
      case 'rejected':
        return 'Ditolak';
      case 'cancelled':
        return 'Dibatalkan';
      default:
        return 'Menunggu HR';
    }
  }

  Future<void> _tambahResign() async {
    final bool? tersimpan = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => const TambahResignScreen(),
      ),
    );
    if (tersimpan == true && mounted) {
      await _fetchSemua();
    }
  }

  Future<void> _review(ResignRequest item, {required bool approve}) async {
    String note = '';
    if (approve) {
      final bool? yakin = await showDialog<bool>(
        context: context,
        builder: (BuildContext ctx) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('Setujui Resign?'),
          content: Text(
            '${item.namaTampil} akan dinonaktifkan dan tidak bisa login lagi. '
            'Datanya tetap tersimpan dan bisa diaktifkan kembali.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Setujui'),
            ),
          ],
        ),
      );
      if (yakin != true || !mounted) return;
    } else {
      final TextEditingController controller = TextEditingController();
      final String? hasil = await showDialog<String>(
        context: context,
        builder: (BuildContext ctx) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('Tolak Pengajuan?'),
          content: TextField(
            controller: controller,
            maxLines: 3,
            decoration: const InputDecoration(
              hintText: 'Tulis alasan penolakan',
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(null),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () {
                final String teks = controller.text.trim();
                if (teks.isEmpty) return;
                Navigator.of(ctx).pop(teks);
              },
              child: const Text('Tolak'),
            ),
          ],
        ),
      );
      controller.dispose();
      if (hasil == null || hasil.isEmpty || !mounted) return;
      note = hasil;
    }

    setState(() => _processingId = item.id);
    try {
      await ResignService.review(id: item.id, approve: approve, note: note);
      if (!mounted) return;
      AppToast.success(
        approve ? 'Resign disetujui' : 'Pengajuan resign ditolak',
      );
      await _fetchSemua();
    } on ResignServiceException catch (e) {
      if (mounted) AppToast.error(e.message);
    } catch (_) {
      if (mounted) AppToast.error('Gagal terhubung ke server');
    } finally {
      if (mounted) setState(() => _processingId = null);
    }
  }

  Future<void> _aktifkanKembali(KaryawanItem item) async {
    final bool? yakin = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Aktifkan Kembali?'),
        content: Text(
          '${item.namaLengkap.isEmpty ? item.username : item.namaLengkap} '
          'akan diaktifkan kembali dan bisa login seperti biasa.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Aktifkan'),
          ),
        ],
      ),
    );
    if (yakin != true || !mounted) return;

    setState(() => _processingId = item.id);
    try {
      await ResignService.reactivate(item.id);
      if (!mounted) return;
      AppToast.success('Karyawan berhasil diaktifkan kembali');
      await _fetchSemua();
    } on ResignServiceException catch (e) {
      if (mounted) AppToast.error(e.message);
    } catch (_) {
      if (mounted) AppToast.error('Gagal terhubung ke server');
    } finally {
      if (mounted) setState(() => _processingId = null);
    }
  }

  Widget _statusChip(String status) {
    final Color color = _statusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        _statusLabel(status),
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }

  Widget _buildLogCard(ResignRequest item) {
    final bool diproses = _processingId == item.id;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SectionCard(
        padding: const EdgeInsets.all(14),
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
                _statusChip(item.status),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              <String>[
                if (item.username.isNotEmpty) '@${item.username}',
                if (item.departmentName.isNotEmpty) item.departmentName,
              ].join(' • '),
              style: const TextStyle(
                fontSize: 11.5,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Periode resign: ${item.periodeLabel}',
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
            if (item.hasAttachment)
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
            if (item.reason.isNotEmpty)
              Text(
                'Alasan: ${item.reason}',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            if (item.leaderNote.isNotEmpty)
              Text(
                'Catatan Head/Atasan Divisi: ${item.leaderNote}',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            if (item.reviewNote.isNotEmpty)
              Text(
                'Catatan HR: ${item.reviewNote}',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            if (item.isPendingLeader) ...<Widget>[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: AppColors.pending.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text(
                  'Menunggu persetujuan Head/Atasan Divisi sebelum diproses HR.',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
            if (item.isWaitingHr) ...<Widget>[
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: diproses
                          ? null
                          : () => _review(item, approve: true),
                      icon: diproses
                          ? const SizedBox(
                              width: 15,
                              height: 15,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.check_rounded, size: 17),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.success,
                      ),
                      label: const Text('Setujui'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed:
                          diproses ? null : () => _review(item, approve: false),
                      icon: const Icon(Icons.close_rounded, size: 17),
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
          ],
        ),
      ),
    );
  }

  Widget _buildKaryawanCard(KaryawanItem item) {
    final bool diproses = _processingId == item.id;
    final String nama =
        item.namaLengkap.isEmpty ? item.username : item.namaLengkap;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SectionCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    nama,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                _statusChip('approved'),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              <String>[
                if (item.username.isNotEmpty) '@${item.username}',
                if (item.departemen.isNotEmpty) item.departemen,
              ].join(' • '),
              style: const TextStyle(
                fontSize: 11.5,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: diproses ? null : () => _aktifkanKembali(item),
                icon: diproses
                    ? const SizedBox(
                        width: 15,
                        height: 15,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.person_add_alt_1_rounded, size: 17),
                label: Text(diproses ? 'Memproses...' : 'Aktifkan Kembali'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _loadingOrError({
    required bool loading,
    required String? error,
    required VoidCallback retry,
  }) {
    if (loading) return const Center(child: CircularProgressIndicator());
    if (error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                error,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.danger),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: retry,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Coba lagi'),
              ),
            ],
          ),
        ),
      );
    }
    return const SizedBox.shrink();
  }

  Widget _buildLogTab() {
    if (_isLoadingLogs || _errorLogs != null) {
      return _loadingOrError(
        loading: _isLoadingLogs,
        error: _errorLogs,
        retry: _fetchLogs,
      );
    }
    if (_logs.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: SectionCard(
          child: AnimatedEmptyState(
            message: 'Belum ada pengajuan resign',
            description: 'Log pengajuan karyawan akan muncul di sini.',
            emoji: '📋',
          ),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      itemCount: _logs.length,
      itemBuilder: (_, int index) => _buildLogCard(_logs[index]),
    );
  }

  Widget _buildKaryawanTab() {
    if (_isLoadingKaryawan || _errorKaryawan != null) {
      return _loadingOrError(
        loading: _isLoadingKaryawan,
        error: _errorKaryawan,
        retry: _fetchKaryawan,
      );
    }
    if (_resigned.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: SectionCard(
          child: AnimatedEmptyState(
            message: 'Belum ada karyawan resign',
            description: 'Karyawan yang resign akan muncul di sini.',
            emoji: '🎉',
          ),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      itemCount: _resigned.length,
      itemBuilder: (_, int index) => _buildKaryawanCard(_resigned[index]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: const GlassAppBar(title: Text('Resign')),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _tambahResign,
          icon: const Icon(Icons.add_rounded),
          label: const Text('Tambah Resign'),
        ),
        body: SafeArea(
          top: false,
          child: Column(
            children: <Widget>[
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 0, 20, 10),
                child: TabBar(
                  labelColor: AppColors.primary,
                  unselectedLabelColor: AppColors.textSecondary,
                  indicatorColor: AppColors.primary,
                  tabs: <Widget>[
                    Tab(text: 'Log Pengajuan'),
                    Tab(text: 'Karyawan Resign'),
                  ],
                ),
              ),
              Expanded(
                child: TabBarView(
                  children: <Widget>[
                    _buildLogTab(),
                    _buildKaryawanTab(),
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
