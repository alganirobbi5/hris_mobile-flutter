import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/glass_app_bar.dart';
import 'edit_karyawan_screen.dart';
import 'hapus_karyawan_screen.dart';
import 'resign_karyawan_screen.dart';
import 'tambah_karyawan_screen.dart';

class UpdateKaryawanScreen extends StatelessWidget {
  const UpdateKaryawanScreen({super.key});

  Widget _card(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        margin: EdgeInsets.zero,
        elevation: 1,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: <Widget>[
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(icon, size: 21, color: AppColors.primary),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        label,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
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
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const GlassAppBar(title: Text('Update Karyawan')),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 116),
          children: <Widget>[
            _card(
              context,
              icon: Icons.person_add_alt_1_rounded,
              label: 'Tambah Karyawan',
              subtitle: 'Daftarkan karyawan baru',
              onTap: () => Navigator.of(context).push<void>(
                MaterialPageRoute<void>(
                  builder: (_) => const TambahKaryawanScreen(),
                ),
              ),
            ),
            _card(
              context,
              icon: Icons.person_outline_rounded,
              label: 'Edit Karyawan',
              subtitle: 'Ubah data karyawan perusahaan',
              onTap: () => Navigator.of(context).push<void>(
                MaterialPageRoute<void>(
                  builder: (_) => const EditKaryawanScreen(),
                ),
              ),
            ),
            _card(
              context,
              icon: Icons.person_remove_rounded,
              label: 'Hapus Karyawan',
              subtitle: 'Hapus data karyawan perusahaan',
              onTap: () => Navigator.of(context).push<void>(
                MaterialPageRoute<void>(
                  builder: (_) => const HapusKaryawanScreen(),
                ),
              ),
            ),
            _card(
              context,
              icon: Icons.person_off_outlined,
              label: 'Resign',
              subtitle: 'Log pengajuan resign dan karyawan resign',
              onTap: () => Navigator.of(context).push<void>(
                MaterialPageRoute<void>(
                  builder: (_) => const ResignKaryawanScreen(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}