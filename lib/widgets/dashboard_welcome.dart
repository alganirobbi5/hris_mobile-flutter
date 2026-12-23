import 'package:flutter/material.dart';

import '../services/app_session.dart';
import '../theme/app_theme.dart';

typedef DashboardNameLoader = Future<String?> Function();
typedef DashboardUsernameLoader = DashboardNameLoader;

class DashboardWelcome extends StatelessWidget {
  const DashboardWelcome({
    super.key,
    this.nameLoader,
    this.usernameLoader,
    this.tanggal,
    this.trailing,
  });

  final DashboardNameLoader? nameLoader;
  final DashboardUsernameLoader? usernameLoader;
  final String? tanggal;

  /// Widget tambahan di kanan sapaan, mis. tombol notifikasi.
  final Widget? trailing;

  static String _sapaan(int hour) {
    if (hour < 11) return 'Selamat pagi';
    if (hour < 15) return 'Selamat siang';
    if (hour < 18) return 'Selamat sore';
    return 'Selamat malam';
  }

  static String _doa(int hour) {
    if (hour < 11) return 'Semoga pagimu segar dan hari ini penuh semangat.';
    if (hour < 15) {
      return 'Semoga siangmu lancar dan ide baik datang silih berganti.';
    }
    if (hour < 18) return 'Semoga soremu tenang dan lelahmu terbayar hasilnya.';
    return 'Semoga malammu nyaman dan besok dibawa haru bahagia.';
  }

  @override
  Widget build(BuildContext context) {
    final int hour = DateTime.now().hour;
    return FutureBuilder<String?>(
      future: nameLoader?.call() ??
          usernameLoader?.call() ??
          Future<String?>.value(
            AppSession.getName() ?? AppSession.getUsername(),
          ),
      builder: (BuildContext context, AsyncSnapshot<String?> snapshot) {
        final String nama = snapshot.data?.trim() ?? '';
        final String tampil = nama.isEmpty ? 'Karyawan' : nama;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: Text(
                    '${_sapaan(hour)}, $tampil!',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                ?trailing,
              ],
            ),
            const SizedBox(height: 3),
            Text(
              _doa(hour),
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.textSecondary,
              ),
            ),
            if (tanggal != null && tanggal!.trim().isNotEmpty) ...<Widget>[
              const SizedBox(height: 2),
              Text(
                tanggal!,
                style: const TextStyle(
                  fontSize: 10.5,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
