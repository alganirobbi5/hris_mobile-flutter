import 'package:flutter/material.dart';

import '../services/resign_service.dart';
import '../theme/app_theme.dart';
import '../widgets/animated_empty_state.dart';
import '../widgets/app_toast.dart';
import '../widgets/glass_app_bar.dart';
import '../widgets/lampiran_preview.dart';
import '../widgets/section_card.dart';

/// Halaman persetujuan resign untuk Head/Atasan Divisi sebelum diteruskan ke HR.
class ApprovalResignScreen extends StatefulWidget {
  const ApprovalResignScreen({super.key});

  @override
  State<ApprovalResignScreen> createState() => _ApprovalResignScreenState();
}

class _ApprovalResignScreenState extends State<ApprovalResignScreen> {
  bool _isLoading = true;
  String? _error;
  List<ResignRequest> _items = const <ResignRequest>[];
  int? _processingId;

  @override
  void initState() {
    super.initState();
    _fetch();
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
        _items = result.items
            .where((ResignRequest item) => item.isPendingLeader)
            .toList();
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

  Future<void> _proses(ResignRequest item, {required bool approve}) async {
    String note = '';
    if (approve) {
      final bool? yakin = await showDialog<bool>(
        context: context,
        builder: (BuildContext ctx) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('Setujui Pengajuan Resign?'),
          content: Text(
            'Pengajuan ${item.namaTampil} akan diteruskan ke HR untuk diproses.',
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
      await ResignService.leaderReview(
        id: item.id,
        approve: approve,
        note: note,
      );
      if (!mounted) return;
      AppToast.success(
        approve
            ? 'Pengajuan diteruskan ke HR'
            : 'Pengajuan resign ditolak',
      );
      await _fetch();
    } on ResignServiceException catch (e) {
      if (mounted) AppToast.error(e.message);
    } catch (_) {
      if (mounted) AppToast.error('Gagal terhubung ke server');
    } finally {
      if (mounted) setState(() => _processingId = null);
    }
  }

  Widget _buildCard(ResignRequest item) {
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
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.pending.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    item.statusLabel,
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.pending,
                    ),
                  ),
                ),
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
            if (item.reason.isNotEmpty)
              Text(
                'Alasan: ${item.reason}',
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
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                Expanded(
                  child: FilledButton.icon(
                    onPressed:
                        diproses ? null : () => _proses(item, approve: true),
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
                        diproses ? null : () => _proses(item, approve: false),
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
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) return const Center(child: CircularProgressIndicator());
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
    if (_items.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: SectionCard(
          child: AnimatedEmptyState(
            message: 'Tidak ada pengajuan menunggu',
            description: 'Pengajuan resign karyawan akan muncul di sini.',
            emoji: '✅',
          ),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _fetch,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        itemCount: _items.length,
        itemBuilder: (_, int index) => _buildCard(_items[index]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const GlassAppBar(title: Text('Persetujuan Resign')),
      body: SafeArea(top: false, child: _buildBody()),
    );
  }
}
