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
    this.processSubmissionTime,
    this.processLeaderName,
    this.processApproverName,
    this.applicantReason,
    this.showApplicantReason = false,
    this.processPendingSubtitle = 'Menunggu persetujuan Head/Atasan Divisi',
    this.processReplyTitle = 'BALASAN HEAD DIVISI',
    this.processReplyActor = 'Head/Atasan Divisi',
    this.processSubmissionSubtitle,
    this.processApprovedSubtitle,
    this.processRejectedSubtitle,
    this.processStep1Title = 'Pengajuan',
    this.processStep2Title = 'Menunggu',
    this.medicalStyle = false,
    this.pipelineStyle = false,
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
  final String? processSubmissionTime;
  final String? processLeaderName;
  final String? processApproverName;
  final String? applicantReason;
  final bool showApplicantReason;
  final String processPendingSubtitle;
  final String processReplyTitle;
  final String processReplyActor;
  final String? processSubmissionSubtitle;
  final String? processApprovedSubtitle;
  final String? processRejectedSubtitle;
  final String processStep1Title;
  final String processStep2Title;
  final bool medicalStyle;
  final bool pipelineStyle;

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
              if (items.any(
                (RiwayatDetailItem item) => item.value.trim().isNotEmpty,
              )) ...<Widget>[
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
                if (medicalStyle)
                  _buildMedicalItems(items)
                else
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
                const SizedBox(height: 8),
                const Divider(height: 1, color: AppColors.border),
                const SizedBox(height: 16),
              ],
              if (processStatus != null &&
                  processStatus!.trim().isNotEmpty) ...<Widget>[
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
              if (showApplicantReason &&
                  (applicantReason ?? '').trim().isNotEmpty) ...<Widget>[
                const SizedBox(height: 20),
                _buildReasonCard(
                  title: 'ALASAN PENGAJUAN',
                  icon: Icons.notes_rounded,
                  color: AppColors.primary,
                  body: applicantReason!.trim(),
                  subtitle: 'Alasan dari karyawan pengaju',
                ),
              ],
              if ((processReason ?? '').trim().isNotEmpty) ...<Widget>[
                const SizedBox(height: 12),
                _buildReasonCard(
                  title: processReplyTitle,
                  icon: Icons.mark_chat_unread_outlined,
                  color: _isRejectedStatus(processStatus ?? '')
                      ? AppColors.danger
                      : AppColors.success,
                  body: processReason!.trim(),
                  subtitle: _isRejectedStatus(processStatus ?? '')
                      ? 'Catatan penolakan dari $processReplyActor'
                      : 'Catatan persetujuan dari $processReplyActor',
                ),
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

  bool _isRejectedStatus(String status) {
    final String normalized = status.trim().toLowerCase();
    return normalized.contains('tolak') || normalized.contains('reject');
  }

  Widget _buildMedicalItems(List<RiwayatDetailItem> items) {
    return Column(
      children: <Widget>[
        for (final RiwayatDetailItem item in items)
          if (item.value.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: AppColors.field,
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: <Widget>[
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(
                        _medicalItemIcon(item.label),
                        size: 19,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            item.label.toUpperCase(),
                            style: const TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.8,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            item.value,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              height: 1.35,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
      ],
    );
  }

  IconData _medicalItemIcon(String label) {
    switch (label.trim()) {
      case 'Pengaju':
        return Icons.person_outline_rounded;
      case 'Diagnosa':
        return Icons.medical_information_outlined;
      case 'RS/Klinik':
        return Icons.local_hospital_outlined;
      default:
        return Icons.info_outline_rounded;
    }
  }

  Widget _buildMedicalPipeline(String status, String? reason) {
    final String normalized = status.trim().toLowerCase();
    final bool isRejected = _isRejectedStatus(status);
    final bool isRead = normalized.contains('dilihat') ||
        normalized.contains('read') ||
        normalized.contains('seen');
    final bool isApproved =
        normalized.contains('setuju') || normalized.contains('approve');
    final bool isDone = isRejected || isApproved || isRead;
    final Color finalColor = isRejected
        ? AppColors.danger
        : (isRead ? AppColors.primary : AppColors.success);
    final String finalLabel =
        isRejected ? 'Ditolak' : (isRead ? 'Dilihat' : 'Disetujui');
    final IconData finalIcon = isRejected
        ? Icons.cancel_rounded
        : (isRead ? Icons.visibility_rounded : Icons.check_circle_rounded);
    final String waktu = (processSubmissionTime ?? '').trim().isNotEmpty
        ? processSubmissionTime!.trim()
        : dateLabel;
    final String approver =
        ((processApproverName ?? '').trim().isNotEmpty
                ? processApproverName
                : processLeaderName)!
            .trim();
    final List<String> labels = <String>[
      processStep1Title,
      processStep2Title,
      finalLabel,
    ];
    final List<String> subtitles = <String>[
      waktu,
      processPendingSubtitle.trim(),
      isDone
          ? (isRejected
              ? (processRejectedSubtitle ?? 'Ditolak oleh $approver')
              : (isRead ? 'Sudah dilihat' : (processApprovedSubtitle ?? 'Disetujui')))
          : 'Menunggu keputusan',
    ];
    final List<IconData> icons = <IconData>[
      Icons.check_circle_rounded,
      isDone ? Icons.check_circle_rounded : Icons.hourglass_top_rounded,
      isDone ? finalIcon : Icons.radio_button_unchecked_rounded,
    ];
    final List<bool> done = <bool>[true, isDone, isDone];

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        for (int i = 0; i < labels.length; i++) ...<Widget>[
          if (i > 0)
            Expanded(
              child: Container(
                margin: const EdgeInsets.only(top: 13),
                height: 2,
                color: done[i] ? finalColor : AppColors.border,
              ),
            ),
          _medicalPipelineStep(
            label: labels[i],
            subtitle: subtitles[i],
            icon: icons[i],
            done: done[i],
            color: i == 2 ? finalColor : AppColors.primary,
          ),
        ],
      ],
    );
  }

  Widget _medicalPipelineStep({
    required String label,
    required String subtitle,
    required IconData icon,
    required bool done,
    required Color color,
  }) {
    return SizedBox(
      width: 96,
      child: Column(
        children: <Widget>[
          Container(
            width: 27,
            height: 27,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: done ? color : AppColors.field,
              border: Border.all(color: done ? color : AppColors.border, width: 1.5),
            ),
            child: Icon(
              icon,
              size: 15,
              color: done ? Colors.white : AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: done ? AppColors.textPrimary : AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            maxLines: 3,
            style: const TextStyle(
              fontSize: 9.5,
              height: 1.3,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProcessTimeline(String status, String? reason) {
    if (medicalStyle || pipelineStyle) {
      return _buildMedicalPipeline(status, reason);
    }
    final String normalized = status.trim().toLowerCase();
    final bool isRejected = _isRejectedStatus(status);
    final bool isRead = normalized.contains('dilihat') ||
        normalized.contains('read') ||
        normalized.contains('seen') ||
        normalized.contains('opened');
    final bool isApproved =
        normalized.contains('setuju') || normalized.contains('approve');
    final bool isDone = isRejected || isApproved || isRead;
    final Color finalColor = isRejected
        ? AppColors.danger
        : (isRead ? AppColors.primary : AppColors.success);
    final String finalLabel =
        isRejected ? 'Ditolak' : (isRead ? 'Dilihat' : 'Disetujui');
    final IconData finalIcon = isRejected
        ? Icons.cancel_rounded
        : (isRead ? Icons.visibility_rounded : Icons.check_circle_rounded);
    final String waktu = (processSubmissionTime ?? '').trim().isNotEmpty
        ? processSubmissionTime!.trim()
        : dateLabel;
    final String approver =
        ((processApproverName ?? '').trim().isNotEmpty
                ? processApproverName
                : processLeaderName)!
            .trim();
    final String submissionSubtitle =
        (processSubmissionSubtitle ?? '').trim().isNotEmpty
            ? processSubmissionSubtitle!.trim()
            : (waktu.isEmpty ? '-' : waktu);
    final String approvedSubtitle =
        (processApprovedSubtitle ?? '').trim().isNotEmpty
            ? processApprovedSubtitle!.trim()
            : 'Telah disetujui oleh $approver';
    final String rejectedSubtitle =
        (processRejectedSubtitle ?? '').trim().isNotEmpty
            ? processRejectedSubtitle!.trim()
            : 'Ditolak oleh $approver';

    return Column(
      children: <Widget>[
        _processStep(
          title: processStep1Title,
          subtitle: submissionSubtitle,
          color: AppColors.success,
          icon: Icons.check_circle_rounded,
          isLast: false,
          isActive: true,
        ),
        _processStep(
          title: processStep2Title,
          subtitle: processPendingSubtitle,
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
              ? (isRejected
                    ? rejectedSubtitle
                    : (isRead ? 'Sudah dilihat' : approvedSubtitle))
              : 'Menunggu keputusan',
          color: isDone ? finalColor : AppColors.border,
          icon: isDone ? finalIcon : Icons.radio_button_unchecked_rounded,
          isLast: true,
          isActive: isDone,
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
                    style: const TextStyle(
                      fontSize: 12,
                      height: 1.4,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReasonCard({
    required String title,
    required IconData icon,
    required Color color,
    required String body,
    String? subtitle,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 15, color: color),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.1,
                        color: color,
                      ),
                    ),
                    if ((subtitle ?? '').trim().isNotEmpty)
                      Text(
                        subtitle!,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            body,
            style: const TextStyle(
              fontSize: 13.5,
              height: 1.6,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}








