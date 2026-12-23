import 'package:flutter/material.dart';

import '../services/app_session.dart';
import '../services/company_profile.dart';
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

  Widget _chip(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final String nama =
        (AppSession.name ?? AppSession.username ?? '').trim();
    final String username = (AppSession.username ?? '').trim();
    final String tampilNama = nama.isEmpty ? 'Pengguna' : nama;
    final String perusahaan = CompanyProfile.current.name.trim();
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            AppColors.primary.withValues(alpha: 0.12),
            AppColors.blue.withValues(alpha: 0.06),
          ],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.18)),
      ),
      child: Row(
        children: <Widget>[
          const ProfileAvatarButton(
            standalone: false,
            interactive: false,
            size: 64,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  tampilNama,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                    color: AppColors.textPrimary,
                  ),
                ),
                if (username.isNotEmpty)
                  Text(
                    '@$username',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                const SizedBox(height: 7),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: <Widget>[
                    _chip(_peran, AppColors.primary),
                    if (perusahaan.isNotEmpty)
                      _chip(perusahaan, AppColors.blue),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
