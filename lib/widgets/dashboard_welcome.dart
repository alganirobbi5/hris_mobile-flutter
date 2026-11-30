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
  });

  final DashboardNameLoader? nameLoader;
  final DashboardUsernameLoader? usernameLoader;
  final String? tanggal;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String?>(
      future: nameLoader?.call() ??
          usernameLoader?.call() ??
          AppSession.resolveUsername(),
      builder: (BuildContext context, AsyncSnapshot<String?> snapshot) {
        final String username = snapshot.data?.trim() ?? '';
        final String greeting =
            username.isEmpty ? 'Hi, Karyawan' : 'Hi, $username';
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              greeting,
              style: const TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
                color: AppColors.textPrimary,
              ),
            ),
            if (tanggal != null && tanggal!.trim().isNotEmpty) ...<Widget>[
              const SizedBox(height: 3),
              Text(
                tanggal!,
                style: const TextStyle(
                  fontSize: 12.5,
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
