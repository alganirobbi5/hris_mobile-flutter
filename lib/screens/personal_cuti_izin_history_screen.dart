import 'package:flutter/material.dart';

import '../services/izin_keluar_service.dart';
import '../services/riwayat_cuti_service.dart';
import '../theme/app_theme.dart';
import '../widgets/glass_app_bar.dart';
import '../widgets/riwayat_cuti_izin_keluar.dart';

class PersonalCutiIzinHistoryScreen extends StatelessWidget {
  const PersonalCutiIzinHistoryScreen({
    super.key,
    this.cutiLoader,
    this.izinLoader,
  });

  final Future<List<RiwayatCutiItem>> Function()? cutiLoader;
  final Future<List<IzinKeluarItem>> Function()? izinLoader;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const GlassAppBar(
        title: Text('Riwayat Cuti & Izin Keluar Saya'),
      ),
      body: SafeArea(
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: <Widget>[
            const Text(
              'Seluruh riwayat cuti dan izin keluar milik akun Anda',
              style: TextStyle(
                fontSize: 12.5,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 12),
            RiwayatCutiIzinKeluar(
              cutiLoader: cutiLoader,
              izinLoader: izinLoader,
            ),
          ],
        ),
      ),
    );
  }
}
