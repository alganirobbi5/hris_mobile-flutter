import 'package:flutter/material.dart';

import '../services/app_session.dart';
import '../services/notif_badge_service.dart';
import '../theme/app_theme.dart';
import '../widgets/badge_dot.dart';
import '../widgets/glass_app_bar.dart';
import '../widgets/profile_menu_card.dart';
import 'approval_cuti_screen.dart';
import 'approval_resign_screen.dart';
import 'hr_ticket_screen.dart';
import 'company_regulation_screen.dart';
import 'medical_claim_screen.dart';
import 'pay_slip_screen.dart';
import 'performance_management_screen.dart';
import 'plan_rute_screen.dart';
import 'resign_request_screen.dart';
import 'riwayat_cuti_izin_semua_screen.dart';

class MenuLainnyaScreen extends StatelessWidget {
  const MenuLainnyaScreen({
    super.key,
    this.canApprove = false,
    this.isLeader = false,
  });

  final bool canApprove;
  final bool isLeader;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const GlassAppBar(
        title: Text('Menu Lainnya'),
        showBackButton: false,
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 116),
          children: <Widget>[
            const ProfileMenuCard(isHr: false),
            const SizedBox(height: 14),
            const Text(
              'MENU KARYAWAN',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 10),
            _buildMenuCard(
              context: context,
              icon: Icons.support_agent_outlined,
              label: 'Ticket HR',
              subtitle: 'Ajukan request dan pantau prosesnya',
              fitur: 'tiket_hr',
              onTap: () => Navigator.of(context).push<void>(
                MaterialPageRoute<void>(
                  builder: (_) => const HrTicketScreen(isHrMode: false),
                ),
              ),
            ),
            if (canApprove)
              _buildMenuCard(
                context: context,
                icon: Icons.fact_check_outlined,
                label: 'Persetujuan',
                subtitle: 'Periksa dan setujui cuti serta izin keluar',
                fitur: 'cuti',
                onTap: () => Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    builder: (_) => const ApprovalCutiScreen(),
                  ),
                ),
              ),
            _buildMenuCard(
              context: context,
              icon: Icons.route_outlined,
              label: 'Route Plan',
              subtitle: 'Agenda catatan perjalanan Anda',
              fitur: 'route_plan',
              onTap: () => Navigator.of(context).push<void>(
                MaterialPageRoute<void>(
                  builder: (_) => const PlanRuteScreen(),
                ),
              ),
            ),
            _buildMenuCard(
              context: context,
              icon: Icons.gavel_rounded,
              label: 'Company Regulation',
              subtitle: 'Dokumen regulasi perusahaan',
              fitur: 'regulasi',
              onTap: () => Navigator.of(context).push<void>(
                MaterialPageRoute<void>(
                  builder: (_) => const CompanyRegulationScreen(),
                ),
              ),
            ),
            _buildMenuCard(
              context: context,
              icon: Icons.medical_services_outlined,
              label: 'Medical Claim',
              subtitle: 'Ajukan dan pantau klaim medis',
              fitur: 'medical',
              onTap: () => Navigator.of(context).push<void>(
                MaterialPageRoute<void>(
                  builder: (_) => const MedicalClaimScreen(),
                ),
              ),
            ),
            _buildMenuCard(
              context: context,
              icon: Icons.receipt_outlined,
              label: 'Pay Slip',
              subtitle: 'Lihat dan unduh slip gaji',
              fitur: 'pay_slip',
              onTap: () => Navigator.of(context).push<void>(
                MaterialPageRoute<void>(
                  builder: (_) => const PaySlipScreen(),
                ),
              ),
            ),
            _buildMenuCard(
              context: context,
              icon: Icons.bar_chart,
              label: 'Performance Management',
              subtitle: 'Kelola penilaan kinerja dan komentar SLT',
              fitur: 'performance',
              onTap: () => Navigator.of(context).push<void>(
                MaterialPageRoute<void>(
                  builder: (_) => const PerformanceManagementScreen(),
                ),
              ),
            ),
            _buildMenuCard(
              context: context,
              icon: Icons.person_off_outlined,
              label: 'Pengajuan Resign',
              subtitle: 'Ajukan resign dan pantau statusnya',
              fitur: 'resign',
              onTap: () => Navigator.of(context).push<void>(
                MaterialPageRoute<void>(
                  builder: (_) => const ResignRequestScreen(),
                ),
              ),
            ),
            if (isLeader || AppSession.isLeader)
              _buildMenuCard(
                context: context,
                icon: Icons.how_to_reg_outlined,
                label: 'Persetujuan Resign',
                subtitle: 'Tinjau pengajuan resign dari karyawan',
                fitur: 'resign',
                onTap: () => Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    builder: (_) => const ApprovalResignScreen(),
                  ),
                ),
              ),
            if (isLeader || AppSession.isLeader)
              _buildMenuCard(
                context: context,
                icon: Icons.history_rounded,
                label: 'Riwayat Cuti & Izin Keluar',
                subtitle: 'Pantau seluruh pengajuan karyawan',
                fitur: 'cuti',
                onTap: () => Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    builder: (_) => const RiwayatCutiIzinSemuaScreen(),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildMenuCard({
    required BuildContext context,
    required IconData icon,
    required String label,
    required String subtitle,
    required VoidCallback onTap,
    String fitur = '',
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        margin: EdgeInsets.zero,
        elevation: 1,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: InkWell(
          onTap: () {
            if (fitur.isNotEmpty) NotifBadgeService.tandaiDibaca(fitur);
            onTap();
          },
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
                  child: BadgeDot(
                    fitur: fitur,
                    child: Icon(icon, size: 21, color: AppColors.primary),
                  ),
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
}
