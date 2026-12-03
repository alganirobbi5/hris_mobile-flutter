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

  @override
  Widget build(BuildContext context) {
    final String authorName = (author ?? '').trim().isEmpty ? '-' : author!.trim();
    return Scaffold(
      appBar: const GlassAppBar(title: Text('Detail Riwayat')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
            Row(children: <Widget>[
              Text(category.toUpperCase(), style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: 2, color: AppColors.textSecondary)),
              const Spacer(),
              Text(dateLabel.toUpperCase(), style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, letterSpacing: 0.6, color: AppColors.textPrimary)),
            ]),
            const SizedBox(height: 10),
            const Divider(height: 1, thickness: 2, color: AppColors.textPrimary),
            const SizedBox(height: 18),
            Text(title, style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w800, height: 1.25, letterSpacing: -0.6, color: AppColors.textPrimary)),
            if (statusLabel != null && statusLabel!.trim().isNotEmpty) ...<Widget>[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: (statusColor ?? AppColors.primary).withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8), border: Border.all(color: (statusColor ?? AppColors.primary).withValues(alpha: 0.3))),
                child: Text(statusLabel!, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: statusColor ?? AppColors.primary)),
              ),
            ],
            const SizedBox(height: 16),
            Row(children: <Widget>[
              Container(width: 28, height: 28, alignment: Alignment.center, decoration: BoxDecoration(border: Border.all(color: AppColors.border), shape: BoxShape.circle), child: Text(authorName.substring(0, 1).toUpperCase(), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.textPrimary))),
              const SizedBox(width: 10),
              Expanded(child: Text(authorName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.textPrimary))),
            ]),
            const SizedBox(height: 18),
            const Divider(height: 1, color: AppColors.border),
            const SizedBox(height: 20),
            if (description != null && description!.trim().isNotEmpty) ...<Widget>[
              Text(description!, style: const TextStyle(fontSize: 14, height: 1.75, color: AppColors.textPrimary)),
              const SizedBox(height: 20),
              const Divider(height: 1, color: AppColors.border),
              const SizedBox(height: 16),
            ],
            const Text('DETAIL', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: 1.6, color: AppColors.textSecondary)),
            const SizedBox(height: 12),
            for (final RiwayatDetailItem item in items)
              if (item.value.trim().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                    Text(item.label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
                    const SizedBox(height: 4),
                    Text(item.value, style: const TextStyle(fontSize: 14, height: 1.5, color: AppColors.textPrimary)),
                  ]),
                ),
            if (attachment != null) ...<Widget>[
              const SizedBox(height: 20),
              const Divider(height: 1, color: AppColors.border),
              const SizedBox(height: 16),
              const Text('LAMPIRAN', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: 1.6, color: AppColors.textSecondary)),
              const SizedBox(height: 12),
              attachment!,
            ],
            if (actions.isNotEmpty) ...<Widget>[
              const SizedBox(height: 20),
              const Divider(height: 1, color: AppColors.border),
              const SizedBox(height: 16),
              Wrap(spacing: 8, runSpacing: 8, children: actions),
            ],
          ]),
        ),
      ),
    );
  }

  static String formatDate(String raw) {
    final DateTime? date = DateTime.tryParse(raw.trim());
    if (date == null) return raw.trim().isEmpty ? '-' : raw.trim();
    return DateFormat('d MMMM yyyy', 'id_ID').format(date);
  }
}
