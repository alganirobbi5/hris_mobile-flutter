import 'package:flutter/material.dart';

import '../services/notif_badge_service.dart';
import '../services/notif_inbox_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_refresh_indicator.dart';
import '../widgets/app_toast.dart';
import '../widgets/glass_app_bar.dart';

/// Pusat notifikasi: semua pemberitahuan terkumpul di satu tempat.
class NotifikasiScreen extends StatefulWidget {
  const NotifikasiScreen({super.key});

  @override
  State<NotifikasiScreen> createState() => _NotifikasiScreenState();
}

class _NotifikasiScreenState extends State<NotifikasiScreen> {
  static const List<String> _bulan = <String>[
    'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
    'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
  ];

  bool _isLoading = true;
  String? _error;
  List<NotifInboxItem> _items = const <NotifInboxItem>[];
  int _unread = 0;
  bool _isMarkingAll = false;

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
      final NotifInboxResult result = await NotifInboxService.fetch();
      if (!mounted) return;
      setState(() {
        _items = result.items;
        _unread = result.unread;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  Future<void> _tandaiSatu(NotifInboxItem item) async {
    if (item.sudahDibaca) return;
    try {
      final int unread = await NotifInboxService.markRead(id: item.id);
      if (item.fitur.isNotEmpty) {
        await NotifBadgeService.tandaiDibaca(item.fitur);
      }
      if (!mounted) return;
      setState(() {
        _items = _items
            .map(
              (NotifInboxItem e) =>
                  e.id == item.id ? e.copyWith(sudahDibaca: true) : e,
            )
            .toList();
        _unread = unread;
      });
    } catch (_) {
      if (mounted) AppToast.error('Gagal menandai notifikasi. Coba lagi.');
    }
  }

  Future<void> _tandaiSemua() async {
    if (_isMarkingAll) return;
    setState(() => _isMarkingAll = true);
    try {
      await NotifInboxService.markRead();
      await NotifBadgeService.tandaiSemuaDibaca();
      if (!mounted) return;
      setState(() {
        _items = _items
            .map((NotifInboxItem e) => e.copyWith(sudahDibaca: true))
            .toList();
        _unread = 0;
      });
      AppToast.success('Semua notifikasi ditandai dibaca.');
    } catch (_) {
      if (mounted) AppToast.error('Gagal menandai semua notifikasi.');
    } finally {
      if (mounted) setState(() => _isMarkingAll = false);
    }
  }

  IconData _iconFor(NotifInboxItem item) {
    switch (item.type.trim().toLowerCase()) {
      case 'announcement':
        return Icons.campaign_outlined;
      case 'leave_request':
      case 'cuti':
        return Icons.event_available_outlined;
      case 'izin_keluar':
      case 'izin_keluar_request':
        return Icons.exit_to_app_rounded;
      case 'hr_ticket':
      case 'tiket_hr':
        return Icons.support_agent_outlined;
      case 'medical_claim':
        return Icons.medical_services_outlined;
      case 'pay_slip':
        return Icons.receipt_long_outlined;
      case 'performance':
        return Icons.bar_chart_rounded;
      case 'room_chat':
      case 'chat':
        return Icons.forum_outlined;
      case 'attendance':
      case 'attendance_self':
      case 'attendance_reminder':
        return Icons.fingerprint_rounded;
      case 'resign':
      case 'resign_request':
        return Icons.person_off_outlined;
      default:
        return Icons.notifications_none_rounded;
    }
  }

  String _waktu(String value) {
    final DateTime? parsed = DateTime.tryParse(value.trim());
    if (parsed == null) return value;
    final DateTime tanggal = parsed.toLocal();
    final int jam12 = tanggal.hour % 12 == 0 ? 12 : tanggal.hour % 12;
    final String menit = tanggal.minute.toString().padLeft(2, '0');
    final String ampm = tanggal.hour < 12 ? 'AM' : 'PM';
    return '${tanggal.day} ${_bulan[tanggal.month - 1]} ${tanggal.year} • '
        '${jam12.toString().padLeft(2, '0')}:$menit $ampm';
  }

  Widget _buildItem(NotifInboxItem item) {
    final bool unread = !item.sudahDibaca;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _tandaiSatu(item),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: unread
                    ? AppColors.primary.withValues(alpha: 0.35)
                    : AppColors.border,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    _iconFor(item),
                    size: 20,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              item.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight:
                                    unread ? FontWeight.w800 : FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                          if (unread)
                            Container(
                              width: 8,
                              height: 8,
                              margin: const EdgeInsets.only(left: 6),
                              decoration: const BoxDecoration(
                                color: AppColors.danger,
                                shape: BoxShape.circle,
                              ),
                            ),
                        ],
                      ),
                      if (item.message.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 2),
                        Text(
                          item.message,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            height: 1.35,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                      const SizedBox(height: 4),
                      Text(
                        _waktu(item.createdAt),
                        style: const TextStyle(
                          fontSize: 10,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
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

    return AppRefreshIndicator(
      onRefresh: _fetch,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  _unread > 0 ? '$_unread belum dibaca' : 'Semua sudah dibaca',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              TextButton(
                onPressed: _isMarkingAll ? null : _tandaiSemua,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(0, 32),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  _isMarkingAll ? 'Memproses...' : 'Tandai semua',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (_items.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(
                child: Text(
                  'Belum ada notifikasi.',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ),
            )
          else
            for (final NotifInboxItem item in _items) _buildItem(item),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const GlassAppBar(title: Text('Notifikasi')),
      body: SafeArea(top: false, child: _buildBody()),
    );
  }
}
