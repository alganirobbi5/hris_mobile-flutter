import 'package:flutter/material.dart';

import '../config/app_version.dart';
import '../theme/app_theme.dart';

/// Tanda merek dan versi aplikasi di paling bawah halaman Profile.
class ProfileVersionFooter extends StatelessWidget {
  const ProfileVersionFooter({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 4),
      child: Center(
        child: Text(
          AppVersion.label,
          style: const TextStyle(
            fontSize: 11,
            color: AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}
