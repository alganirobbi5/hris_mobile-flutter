import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../theme/app_theme.dart';
import '../widgets/glass_app_bar.dart';

class RiwayatDetailItem {
  const RiwayatDetailItem({required this.label, required this.value});
  final String label;
  final String value;
}

class RiwayatDetailScreen extends StatelessWidget {
  const RiwayatDetailScreen({
    super.key,
    required this.title,
    required this.category,
    required this.dateLabel,
    required this.items,
    this.statusLabel,
    this.statusColor,
    this.author,
    this.description,
    this.attachment,
    this.actions = const <Widget>[],
    this.showStatusBadge = true,
    this.authorIcon,
    this.processStatus,
    this.processReason,
  });

  final String title;
  final String category;
  final String dateLabel;
  final List<RiwayatDetailItem> items;
  final String? statusLabel;
  final Color? statusColor;
  final String? author;
  final String? description;
  final Widget? attachment;
  final List<Widget> actions;
  final bool showStatusBadge;
  final IconData? authorIcon;
  final String? processStatus;
  final String? processReason;

  @override
  Widget build(BuildContext context) {
    final String authorName = (author ?? '').trim().isEmpty
        ? '-'
        : author!.trim();
    final String status = (statusLabel ?? '').trim();
    return Scaffold(
      appBar: const GlassAppBar(title: Text('Detail Riwayat')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Text(
                    category.toUpperCase(),
                    style: const TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 2,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    dateLabel.toUpperCase(),
                    style: const TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              const Divider(
                height: 1,
                thickness: 2,
                color: AppColors.textPrimary,
              ),
              const SizedBox(height: 18),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 25,
                  fontWeight: FontWeight.w800,
                  height: 1.25,
                  letterSpacing: -0.6,
                  color: AppColors.textPrimary,
                ),
              ),
              if (showStatusBadge && status.isNotEmpty) ...<Widget>[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: (statusColor ?? AppColors.primary).withValues(
                      alpha: 0.1,
                    ),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: (statusColor ?? AppColors.primary).withValues(
                        alpha: 0.3,
                      ),
                    ),
                  ),
                  child: Text(
                    status,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: statusColor ?? AppColors.primary,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Row(
                children: <Widget>[
                  Container(
                    width: 32,
                    height: 32,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.field,
                      border: Border.all(color: AppColors.border),
                      shape: BoxShape.circle,
                    ),
                    child: authorIcon != null
                        ? Icon(authorIcon, size: 16, color: AppColors.primary)
                        : Text(
                            authorName.substring(0, 1).toUpperCase(),
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
                            ),
                          ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      authorName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              const Divider(height: 1, color: AppColors.border),
              const SizedBox(height: 20),
              if (description != null &&
                  description!.trim().isNotEmpty) ...<Widget>[
                Text(
                  description!,
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.75,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 20),
                const Divider(height: 1, color: AppColors.border),
                const SizedBox(height: 16),
              ],
              const Text(
                'DETAIL',
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.6,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 12),
              for (final RiwayatDetailItem item in items)
                if (item.value.trim().isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          item.label,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          item.value,
                          style: const TextStyle(
                            fontSize: 14,
                            height: 1.5,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
              if (processStatus != null &&
                  processStatus!.trim().isNotEmpty) ...<Widget>[
                const SizedBox(height: 20),
                const Divider(height: 1, color: AppColors.border),
                const SizedBox(height: 16),
                const Text(
                  'PROSES',
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.6,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 14),
                _buildProcessTimeline(processStatus!, processReason),
              ],
              if (attachment != null) ...<Widget>[
                const SizedBox(height: 20),
                const Divider(height: 1, color: AppColors.border),
                const SizedBox(height: 16),
                const Text(
                  'LAMPIRAN',
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.6,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 12),
                attachment!,
              ],
              if (actions.isNotEmpty) ...<Widget>[
                const SizedBox(height: 20),
                const Divider(height: 1, color: AppColors.border),
                const SizedBox(height: 16),
                Wrap(spacing: 8, runSpacing: 8, children: actions),
              ],
            ],
          ),
        ),
      ),
    );
  }

  static String formatDate(String raw) {
    final DateTime? date = DateTime.tryParse(raw.trim());
    if (date == null) return raw.trim().isEmpty ? '-' : raw.trim();
    return DateFormat('d MMMM yyyy', 'id_ID').format(date);
  }

  Widget _buildProcessTimeline(String status, String? reason) {
    final String normalized = status.trim().toLowerCase();
    final bool isRejected =
        normalized.contains('tolak') || normalized.contains('reject');
    final bool isApproved =
        normalized.contains('setuju') || normalized.contains('approve');
    final bool isDone = isRejected || isApproved;
    final Color finalColor = isRejected ? AppColors.danger : AppColors.success;
    final String finalLabel = isRejected ? 'Ditolak' : 'Disetujui';
    final IconData finalIcon = isRejected
        ? Icons.cancel_rounded
        : Icons.check_circle_rounded;
    final String reasonText = (reason ?? '').trim();

    return Column(
      children: <Widget>[
        _processStep(
          title: 'Pengajuan',
          subtitle: 'Pengajuan berhasil dikirim',
          color: AppColors.success,
          icon: Icons.check_circle_rounded,
          isLast: false,
          isActive: true,
        ),
        _processStep(
          title: 'Menunggu',
          subtitle: isDone
              ? 'Pengajuan sudah diproses'
              : 'Menunggu persetujuan SLT',
          color: isDone ? AppColors.success : AppColors.warning,
          icon: isDone
              ? Icons.check_circle_rounded
              : Icons.radio_button_checked_rounded,
          isLast: false,
          isActive: true,
        ),
        _processStep(
          title: finalLabel,
          subtitle: isDone
              ? (isRejected ? 'Pengajuan ditolak' : 'Pengajuan disetujui')
              : 'Menunggu keputusan',
          color: isDone ? finalColor : AppColors.border,
          icon: isDone ? finalIcon : Icons.radio_button_unchecked_rounded,
          isLast: true,
          isActive: isDone,
          reason: isDone && reasonText.isNotEmpty ? reasonText : null,
        ),
      ],
    );
  }

  Widget _processStep({
    required String title,
    required String subtitle,
    required Color color,
    required IconData icon,
    required bool isLast,
    required bool isActive,
    String? reason,
  }) {
    final Color textColor = isActive
        ? AppColors.textPrimary
        : AppColors.textSecondary;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 28,
            child: Column(
              children: <Widget>[
                Icon(icon, size: 22, color: color),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      color: color.withValues(alpha: 0.35),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: textColor,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.4,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  if (reason != null && reason.trim().isNotEmpty) ...<Widget>[
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: color.withValues(alpha: 0.2)),
                      ),
                      child: Text(
                        'Reason : ${reason.trim()}',
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.5,
                          color: textColor,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
