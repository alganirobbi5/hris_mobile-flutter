import 'package:flutter/material.dart';

import '../widgets/glass_app_bar.dart';

import '../theme/app_theme.dart';
import 'approval_cuti_screen.dart';
import 'atur_jam_screen.dart';
import 'edit_perusahaan_screen.dart';
import 'hr_ticket_screen.dart';
import 'kelola_hr_admin_screen.dart';
import 'kelola_kategori_screen.dart';
import 'kelola_kuota_cuti_screen.dart';
import 'kelola_divisi_departemen_screen.dart';
import 'company_regulation_screen.dart';
import 'medical_claim_screen.dart';
import 'pay_slip_screen.dart';
import 'performance_management_screen.dart';
import 'kontak_karyawan_screen.dart';
import 'kelola_perusahaan_screen.dart';
import 'laporan_screen.dart';
import 'riwayat_cuti_izin_semua_screen.dart';
import 'ubah_lokasi_screen.dart';
import 'update_karyawan_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.isHr,
    required this.canApprove,
    this.isSuperAdmin = false,
  });

  final bool isHr;
  final bool canApprove;
  final bool isSuperAdmin;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  Future<void> _bukaEditPerusahaan() async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => const EditPerusahaanScreen()),
    );
  }

  void _push(Widget screen) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => screen),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const GlassAppBar(title: Text('Settings'), showBackButton: false),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 116),
          children: <Widget>[
            if (widget.isSuperAdmin) ...<Widget>[
              const _SectionHeader(title: 'MENU SUPER ADMIN'),
              _buildMenuCard(
                context: context,
                icon: Icons.business_outlined,
                label: 'Kelola Perusahaan',
                subtitle: 'Daftar dan tambah perusahaan',
                onTap: () => _push(const KelolaPerusahaanScreen()),
              ),
              _buildMenuCard(
                context: context,
                icon: Icons.admin_panel_settings_outlined,
                label: 'Kelola HR / Admin',
                subtitle: 'Daftar dan tambah akun HR/Admin',
                onTap: () => _push(const KelolaHrAdminScreen()),
              ),
            ] else ...<Widget>[
              ..._buildCategory('Perusahaan & Operasional', _perusahaanEntries()),
              ..._buildCategory('Manajemen Karyawan', _karyawanEntries()),
              ..._buildCategory('Cuti, Izin & Persetujuan', _cutiEntries()),
              ..._buildCategory('Kompensasi, Kinerja & Klaim', _kompensasiEntries()),
              ..._buildCategory('Layanan HR, Regulasi & Laporan', _layananEntries()),
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> _buildCategory(String title, List<_MenuEntry> entries) {
    if (entries.isEmpty) return <Widget>[];
    return <Widget>[
      _SectionHeader(title: title),
      for (final _MenuEntry entry in entries)
        _buildMenuCard(
          context: context,
          icon: entry.icon,
          label: entry.label,
          subtitle: entry.subtitle,
          onTap: entry.onTap,
        ),
    ];
  }

  List<_MenuEntry> _perusahaanEntries() {
    if (!widget.isHr) return <_MenuEntry>[];
    return <_MenuEntry>[
      _MenuEntry(
        icon: Icons.business_center_outlined,
        label: 'Edit Perusahaan',
        subtitle: 'Ubah nama dan kode perusahaan',
        onTap: _bukaEditPerusahaan,
      ),
      _MenuEntry(
        icon: Icons.add_location_alt_rounded,
        label: 'Ubah Lokasi',
        subtitle: 'Kelola, tambah, edit, dan hapus lokasi absensi',
        onTap: () => _push(const UbahLokasiScreen()),
      ),
      _MenuEntry(
        icon: Icons.access_time_rounded,
        label: 'Atur Jam Kerja',
        subtitle: 'Atur jam masuk dan pulang kerja',
        onTap: () => _push(const AturJamScreen()),
      ),
      _MenuEntry(
        icon: Icons.account_tree_outlined,
        label: 'Kelola Divisi & Departemen',
        subtitle: 'Tambah atau edit divisi dan departemen',
        onTap: () => _push(const KelolaDivisiDepartemenScreen()),
      ),
    ];
  }

  List<_MenuEntry> _karyawanEntries() {
    if (!widget.isHr) return <_MenuEntry>[];
    return <_MenuEntry>[
      _MenuEntry(
        icon: Icons.manage_accounts_rounded,
        label: 'Update Karyawan',
        subtitle: 'Tambah, edit, atau hapus data karyawan',
        onTap: () => _push(const UpdateKaryawanScreen()),
      ),
      _MenuEntry(
        icon: Icons.chat_bubble_outlined,
        label: 'Hubungi Karyawan',
        subtitle: 'ID Card dan chat WhatsApp karyawan',
        onTap: () => _push(const KontakKaryawanScreen()),
      ),
    ];
  }

  List<_MenuEntry> _cutiEntries() {
    final List<_MenuEntry> entries = <_MenuEntry>[];
    if (widget.canApprove) {
      entries.add(_MenuEntry(
        icon: Icons.fact_check_outlined,
        label: 'Persetujuan',
        subtitle: 'Periksa dan setujui cuti serta izin keluar',
        onTap: () => _push(const ApprovalCutiScreen()),
      ));
    }
    if (widget.isHr) {
      entries.add(_MenuEntry(
        icon: Icons.category_outlined,
        label: 'Kelola Kategori Pengajuan',
        subtitle: 'Tambah atau hapus tipe request, cuti, dan izin',
        onTap: () => _push(const KelolaKategoriScreen()),
      ));
      entries.add(_MenuEntry(
        icon: Icons.schedule_rounded,
        label: 'Kelola Kuota Cuti',
        subtitle: 'Tambah kuota cuti karyawan',
        onTap: () => _push(const KelolaKuotaCutiScreen()),
      ));
      entries.add(_MenuEntry(
        icon: Icons.history_rounded,
        label: 'Riwayat Cuti & Izin Keluar',
        subtitle: 'Pantau seluruh pengajuan karyawan',
        onTap: () => _push(const RiwayatCutiIzinSemuaScreen()),
      ));
    }
    return entries;
  }

  List<_MenuEntry> _kompensasiEntries() {
    if (!widget.isHr) return <_MenuEntry>[];
    return <_MenuEntry>[
      _MenuEntry(
        icon: Icons.receipt_outlined,
        label: 'Pay Slip',
        subtitle: 'Lihat dan unduh slip gaji',
        onTap: () => _push(const PaySlipScreen()),
      ),
      _MenuEntry(
        icon: Icons.medical_services_outlined,
        label: 'Medical Claim',
        subtitle: 'Kelola klaim medis karyawan',
        onTap: () => _push(const MedicalClaimScreen()),
      ),
      _MenuEntry(
        icon: Icons.bar_chart,
        label: 'Performance Management',
        subtitle: 'Kelola penilaian kinerja dan komentar SLT',
        onTap: () => _push(const PerformanceManagementScreen()),
      ),
    ];
  }

  List<_MenuEntry> _layananEntries() {
    if (!widget.isHr) return <_MenuEntry>[];
    return <_MenuEntry>[
      _MenuEntry(
        icon: Icons.support_agent_outlined,
        label: 'Ticket HR',
        subtitle: 'Pantau tiket masuk dan lampirkan file balasan',
        onTap: () => _push(const HrTicketScreen()),
      ),
      _MenuEntry(
        icon: Icons.gavel_rounded,
        label: 'Company Regulation',
        subtitle: 'Dokumen regulasi perusahaan',
        onTap: () => _push(const CompanyRegulationScreen()),
      ),
      _MenuEntry(
        icon: Icons.description_outlined,
        label: 'Laporan',
        subtitle: 'Lihat dan unduh laporan absensi',
        onTap: () => _push(const LaporanScreen()),
      ),
    ];
  }

  Widget _buildMenuCard({
    required BuildContext context,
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
}

class _MenuEntry {
  const _MenuEntry({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String subtitle;
  final VoidCallback onTap;
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.8,
          color: AppColors.textSecondary,
        ),
      ),
    );
  }
}
