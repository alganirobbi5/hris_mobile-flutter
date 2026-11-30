import 'package:flutter/material.dart';

import '../screens/hr_ticket_screen.dart';
import '../screens/room_chat_screen.dart';
import '../services/app_session.dart';
import '../theme/app_theme.dart';

typedef DashboardNameLoader = Future<String?> Function();

class DashboardWelcome extends StatelessWidget {
  const DashboardWelcome({super.key, this.nameLoader});

  final DashboardNameLoader? nameLoader;

  static String _sapaan(int hour) {
    if (hour < 11) return 'Selamat pagi';
    if (hour < 15) return 'Selamat siang';
    if (hour < 18) return 'Selamat sore';
    return 'Selamat malam';
  }

  static String _doa(int hour) {
    if (hour < 11) return 'Semoga pagimu segar dan hari ini penuh semangat.';
    if (hour < 15) return 'Semoga siangmu lancar dan ide baik datang silih berganti.';
    if (hour < 18) return 'Semoga soremu tenang dan lelahmu terbayar hasilnya.';
    return 'Semoga malammu nyaman dan besok dibawa haru bahagia.';
  }

  @override
  Widget build(BuildContext context) {
    final int hour = DateTime.now().hour;
    return FutureBuilder<String?>(
      future: nameLoader?.call() ??
          Future<String?>.value(AppSession.getName() ?? AppSession.getUsername()),
      builder: (BuildContext context, AsyncSnapshot<String?> snapshot) {
        final String nama = snapshot.data?.trim() ?? '';
        final String namaTampil = nama.isEmpty ? 'Karyawan' : nama;
        final String greeting = '${_sapaan(hour)}, @$namaTampil!';
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              greeting,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _doa(hour),
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 14),
            _buildShortcut(
              icon: Icons.support_agent_outlined,
              label: 'Open Tiket HR',
              subtitle: 'Ajukan request dan pantau prosesnya',
              onTap: () => Navigator.of(context).push<void>(
                MaterialPageRoute<void>(
                  builder: (_) => const HrTicketScreen(),
                ),
              ),
            ),
            const SizedBox(height: 10),
            _buildShortcut(
              icon: Icons.forum_outlined,
              label: 'Room Chat Karyawan',
              subtitle: 'Obrolan grup dan private rekan kerja',
              onTap: () => Navigator.of(context).push<void>(
                MaterialPageRoute<void>(
                  builder: (_) => const RoomChatScreen(),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildShortcut({
    required IconData icon,
    required String label,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.09),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 19, color: AppColors.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      label,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded,
                  color: AppColors.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}
