import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../screens/login_screen.dart';
import '../services/app_session.dart';
import 'primary_button.dart';

/// Tombol logout dengan konfirmasi, dipakai di halaman Profile.
class ProfileLogoutButton extends StatelessWidget {
  const ProfileLogoutButton({super.key});

  Future<void> _konfirmasi(BuildContext context) async {
    final bool? yakin = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Konfirmasi'),
        content: const Text('Apakah Anda yakin ingin keluar?'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Ya', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (yakin != true) return;
    await AppSession.clear();
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.remove('laporan_tanggal');
    if (!context.mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
      (Route<dynamic> route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return DangerButton(
      label: 'Logout',
      icon: Icons.logout_rounded,
      onPressed: () => _konfirmasi(context),
    );
  }
}
