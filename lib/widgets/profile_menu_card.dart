import 'package:flutter/material.dart';

import '../screens/profil_screen.dart';
import '../services/app_session.dart';
import '../theme/app_theme.dart';
import 'profile_avatar_button.dart';

/// Kartu profil sederhana untuk halaman Settings dan Menu Lainnya.
class ProfileMenuCard extends StatelessWidget {
  const ProfileMenuCard({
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
    final String tampilNama = nama.isEmpty ? 'Pengguna' : nama;
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => Navigator.of(context).push<void>(
          MaterialPageRoute<void>(builder: (_) => const ProfilScreen()),
        ),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: <Widget>[
              const ProfileAvatarButton(standalone: false),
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
                    const SizedBox(height: 2),
                    Text(
                      _peran,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
