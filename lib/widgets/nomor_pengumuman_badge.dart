import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class NomorPengumumanBadge extends StatelessWidget {
  const NomorPengumumanBadge({super.key, required this.nomor});

  final String? nomor;

  static String label(String? value) {
    final String trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) return '';
    if (trimmed.toUpperCase().startsWith('NO.')) return trimmed;
    return 'NO. $trimmed';
  }

  @override
  Widget build(BuildContext context) {
    final String text = label(nomor);
    if (text.isEmpty) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.3,
          color: AppColors.primary,
        ),
      ),
    );
  }
}
