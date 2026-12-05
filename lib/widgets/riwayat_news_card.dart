import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class RiwayatNewsCard extends StatelessWidget {
  const RiwayatNewsCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.dateLabel,
    required this.onTap,
    this.category = 'RIWAYAT',
    this.statusLabel,
    this.statusColor,
    this.author,
    this.authorIcon,
    this.showAuthor = true,
    this.featured = false,
    this.trailing,
  });

  final String title;
  final String subtitle;
  final String dateLabel;
  final VoidCallback onTap;
  final String category;
  final String? statusLabel;
  final Color? statusColor;
  final String? author;
  final IconData? authorIcon;
  final bool showAuthor;
  final bool featured;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final String authorName = (author ?? '').trim().isEmpty
        ? '-'
        : author!.trim();
    final Widget content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (featured)
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text(
              'RIWAYAT TERBARU',
              style: TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.4,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                category.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              dateLabel.toUpperCase(),
              style: const TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.4,
                color: AppColors.textSecondary,
              ),
            ),
            if (trailing != null) ...<Widget>[
              const SizedBox(width: 4),
              trailing!,
            ],
          ],
        ),
        const SizedBox(height: 10),
        const Divider(height: 1, thickness: 1, color: AppColors.border),
        const SizedBox(height: 14),
        Text(
          title,
          maxLines: featured ? 3 : 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: featured ? 21 : 16,
            fontWeight: FontWeight.w800,
            height: 1.25,
            letterSpacing: -0.3,
            color: AppColors.textPrimary,
          ),
        ),
        if (statusLabel != null && statusLabel!.trim().isNotEmpty) ...<Widget>[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: (statusColor ?? AppColors.primary).withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              statusLabel!,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: statusColor ?? AppColors.primary,
              ),
            ),
          ),
        ],
        const SizedBox(height: 8),
        Text(
          subtitle,
          maxLines: featured ? 3 : 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 12.5,
            height: 1.55,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: <Widget>[
            if (showAuthor) ...<Widget>[
              Container(
                width: 24,
                height: 24,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  border: Border.all(color: AppColors.border),
                  borderRadius: BorderRadius.circular(50),
                ),
                child: authorIcon != null
                    ? Icon(authorIcon, size: 13, color: AppColors.textPrimary)
                    : Text(
                        authorName.substring(0, 1).toUpperCase(),
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  authorName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ] else
              const Spacer(),
            const Text(
              'LIHAT DETAIL',
              style: TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 1,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(width: 4),
            const Icon(
              Icons.arrow_forward_rounded,
              size: 14,
              color: AppColors.textPrimary,
            ),
          ],
        ),
      ],
    );

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.border, width: featured ? 1.4 : 1),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.all(featured ? 20 : 16),
            child: featured
                ? content
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Container(
                        width: 2,
                        constraints: const BoxConstraints(minHeight: 96),
                        color: AppColors.textPrimary,
                      ),
                      const SizedBox(width: 14),
                      Expanded(child: content),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
