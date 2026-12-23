import 'package:flutter/material.dart';

import '../services/app_session.dart';
import '../theme/app_theme.dart';
import 'profile_avatar_button.dart';

/// Tampilan info profil langsung (bukan tombol) untuk halaman Profile.
class ProfileInfoCard extends StatelessWidget {
  const ProfileInfoCard({
    super.key,
    this.isHr = false,
    this.isSuperAdmin = false,
  });

  final bool isHr;
  final bool isSuperAdmin;

  String get _peran {
    if (isSuperAdmin) return 'Super Admin';
    if (isHr) return 'HR / Admin';
    if (AppSession.isLeader) return 'SLT / Leader';
    return 'Karyawan';
  }

  @override
  Widget build(BuildContext context) {
    final String nama =
        (AppSession.name ?? AppSession.username ?? '').trim();
    final String username = (AppSession.username ?? '').trim();
    final String tampilNama = nama.isEmpty ? 'Pengguna' : nama;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: <Widget>[
          const ProfileAvatarButton(standalone: false, interactive: false),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  tampilNama,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                if (username.isNotEmpty)
                  Text(
                    '@$username',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
                  ),
                const SizedBox(height: 2),
                Text(
                  _peran,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
