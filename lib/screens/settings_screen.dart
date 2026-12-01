import 'package:flutter/material.dart';

import '../services/company_profile.dart';
import '../theme/app_theme.dart';
import '../widgets/company_logo_badge.dart';
import '../widgets/glass_app_bar.dart';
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

  List<_MenuCategory> get _categories => <_MenuCategory>[
        _MenuCategory(
          icon: Icons.apartment_rounded,
          title: 'Perusahaan & Operasional',
          summary: 'Edit perusahaan, divisi & departemen, lokasi, dan jam kerja',
          entries: _perusahaanEntries(),
        ),
        _MenuCategory(
          icon: Icons.groups_2_outlined,
          title: 'Manajemen Karyawan',
          summary: 'Update data karyawan dan hubungi karyawan',
          entries: _karyawanEntries(),
        ),
        _MenuCategory(
          icon: Icons.event_available_outlined,
          title: 'Cuti, Izin & Persetujuan',
          summary: 'Persetujuan, kuota cuti, riwayat, dan kategori pengajuan',
          entries: _cutiEntries(),
        ),
        _MenuCategory(
          icon: Icons.account_balance_wallet_outlined,
          title: 'Kompensasi, Kinerja & Klaim',
          summary: 'Pay slip, medical claim, dan performance management',
          entries: _kompensasiEntries(),
        ),
        _MenuCategory(
          icon: Icons.support_agent_outlined,
          title: 'Layanan HR, Regulasi & Laporan',
          summary: 'Tiket HR, company regulation, dan laporan absensi',
          entries: _layananEntries(),
        ),
      ];

  List<_MenuCategory> get _visibleCategories =>
      _categories.where((_MenuCategory c) => c.entries.isNotEmpty).toList();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const GlassAppBar(title: Text('Settings'), showBackButton: false),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 116),
          children: <Widget>[
            const _SettingsHeader(),
            const SizedBox(height: 20),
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
              for (final _MenuCategory category in _visibleCategories)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _CategoryCard(
                    category: category,
                    onTap: () => _openCategory(category),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _openCategory(_MenuCategory category) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext ctx) => _CategorySheet(category: category),
    );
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
        icon: Icons.account_tree_outlined,
        label: 'Kelola Divisi & Departemen',
        subtitle: 'Tambah atau edit divisi dan departemen',
        onTap: () => _push(const KelolaDivisiDepartemenScreen()),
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
      entries.add(_MenuEntry(
        icon: Icons.category_outlined,
        label: 'Kelola Kategori Pengajuan',
        subtitle: 'Tambah atau hapus tipe request, cuti, dan izin',
        onTap: () => _push(const KelolaKategoriScreen()),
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
        label: 'Open Tiket HR',
        subtitle: 'Pantau tiket masuk dan lampirkan file balasan',
        onTap: () => _push(const HrTicketScreen(isHrMode: true)),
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

class _MenuCategory {
  const _MenuCategory({
    required this.icon,
    required this.title,
    required this.summary,
    required this.entries,
  });

  final IconData icon;
  final String title;
  final String summary;
  final List<_MenuEntry> entries;
}

class _CountBadge extends StatelessWidget {
  const _CountBadge({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: AppColors.primary,
        ),
      ),
    );
  }
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({required this.category, required this.onTap});

  final _MenuCategory category;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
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
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(category.icon, size: 23, color: AppColors.primary),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            category.title,
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        _CountBadge(text: '${category.entries.length} Fitur'),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      category.summary,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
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

class _CategorySheet extends StatelessWidget {
  const _CategorySheet({required this.category});

  final _MenuCategory category;

  @override
  Widget build(BuildContext context) {
    final double maxHeight = MediaQuery.of(context).size.height * 0.85;
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              margin: const EdgeInsets.only(top: 10, bottom: 4),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(category.icon, size: 21, color: AppColors.primary),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      category.title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  _CountBadge(text: '${category.entries.length} Fitur'),
                ],
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                children: <Widget>[
                  for (final _MenuEntry entry in category.entries)
                    _SubMenuItem(entry: entry),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SubMenuItem extends StatelessWidget {
  const _SubMenuItem({required this.entry});

  final _MenuEntry entry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: AppColors.field,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () {
            Navigator.of(context).pop();
            entry.onTap();
          },
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: <Widget>[
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(entry.icon, size: 19, color: AppColors.primary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        entry.label,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        entry.subtitle,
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
                  size: 20,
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

class _SettingsHeader extends StatefulWidget {
  const _SettingsHeader();

  @override
  State<_SettingsHeader> createState() => _SettingsHeaderState();
}

class _SettingsHeaderState extends State<_SettingsHeader> {
  String _companyName = CompanyProfile.current.name;

  @override
  void initState() {
    super.initState();
    _load();
    CompanyProfile.revision.addListener(_load);
  }

  @override
  void dispose() {
    CompanyProfile.revision.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final CompanyProfileData data = await CompanyProfile.load();
    if (!mounted) return;
    setState(() => _companyName = data.name.trim());
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: <Color>[AppColors.primary, AppColors.primaryDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.25),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: <Widget>[
          const CompanyLogoBadge(standalone: false),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Text(
                  'Settings',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _companyName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.white.withValues(alpha: 0.9),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          const _InitialBadge(),
        ],
      ),
    );
  }
}

class _InitialBadge extends StatelessWidget {
  const _InitialBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 42,
      height: 42,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.18),
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white.withValues(alpha: 0.5)),
      ),
      child: const Text(
        'H',
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w800,
          color: Colors.white,
        ),
      ),
    );
  }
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
