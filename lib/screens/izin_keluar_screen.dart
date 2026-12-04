import 'package:flutter/material.dart';

import '../services/app_session.dart';
import '../services/company_option_service.dart';
import '../services/cuti_kategori.dart';
import '../services/izin_keluar_service.dart';
import '../services/pengajuan_kategori_service.dart';
import '../widgets/glass_app_bar.dart';
import '../services/leave_leader_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_text_field.dart';
import '../widgets/primary_button.dart';
import '../widgets/section_card.dart';
import '../widgets/app_refresh_indicator.dart';

class IzinKeluarScreen extends StatefulWidget {
  const IzinKeluarScreen({
    super.key,
    this.embedded = false,
    this.loader,
    this.leaderLoader,
  });

  final bool embedded;
  final Future<List<IzinKeluarItem>> Function()? loader;
  final Future<LeaveLeadersResult> Function()? leaderLoader;

  @override
  State<IzinKeluarScreen> createState() => _IzinKeluarScreenState();
}

class _IzinKeluarScreenState extends State<IzinKeluarScreen> {
  List<String> _kategoriList = IzinKeluarKategori.daftar;

  final TextEditingController _alasanController = TextEditingController();

  bool _isSubmitting = false;
  List<IzinKeluarItem> _items = const <IzinKeluarItem>[];

  DateTime _tanggal = DateTime.now();
  TimeOfDay _jamKeluar = TimeOfDay.now();
  TimeOfDay _jamKembali = TimeOfDay(
    hour: (TimeOfDay.now().hour + 2) % 24,
    minute: TimeOfDay.now().minute,
  );
  bool _kembaliKeKantor = true;
  String _kategori = IzinKeluarKategori.daftar.first;
  List<LeaveLeader> _leaders = const <LeaveLeader>[];
  int? _selectedLeaderId;
  int _leaderFieldToken = 0;

  @override
  void initState() {
    super.initState();
    CompanyOptionService.revision.addListener(_onOptionsChanged);
    LeaveLeaderService.revision.addListener(_onLeadersChanged);
    _fetchLeaders();
    _fetchData();
    _muatKategori();
  }

  void _onOptionsChanged() => _muatKategori();

  void _onLeadersChanged() {
    if (mounted) _fetchLeaders();
  }

  Future<void> _muatKategori() async {
    final List<String> daftar = await PengajuanKategoriService.izin();
    if (!mounted) return;
    setState(() {
      _kategoriList = daftar;
      if (!daftar.contains(_kategori)) _kategori = daftar.first;
    });
  }

  bool _isLoadingLeaders = false;
  String? _leaderError;

  Future<void> _fetchLeaders() async {
    if (!mounted) return;
    setState(() {
      _isLoadingLeaders = true;
      _leaderError = null;
    });
    try {
      final int? currentUserId = await AppSession.resolveUserId();
      final LeaveLeadersResult result = widget.leaderLoader != null
          ? await widget.leaderLoader!()
          : await LeaveLeaderService.fetch();
      if (!mounted) return;
      final List<LeaveLeader> leaders = LeaveLeaderService.tanpaDiriSendiri(
        result.leaders,
        currentUserId,
      );
      setState(() {
        _leaders = leaders;
        _isLoadingLeaders = false;
        if (_selectedLeaderId != null &&
            !leaders.any((LeaveLeader l) => l.userId == _selectedLeaderId)) {
          _selectedLeaderId = null;
          _leaderFieldToken++;
        }
      });
    } on LeaveLeaderException catch (e) {
      if (!mounted) return;
      setState(() {
        _leaders = const <LeaveLeader>[];
        _isLoadingLeaders = false;
        _selectedLeaderId = null;
        _leaderError = e.message;
        _leaderFieldToken++;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _leaders = const <LeaveLeader>[];
        _isLoadingLeaders = false;
        _selectedLeaderId = null;
        _leaderError = 'Gagal memuat daftar SLT.';
        _leaderFieldToken++;
      });
    }
  }

  @override
  void dispose() {
    CompanyOptionService.revision.removeListener(_onOptionsChanged);
    LeaveLeaderService.revision.removeListener(_onLeadersChanged);
    _alasanController.dispose();
    super.dispose();
  }

  Future<void> _fetchData() async {
    try {
      final List<IzinKeluarItem> items = widget.loader != null
          ? await widget.loader!()
          : await IzinKeluarService.fetch();
      if (!mounted) return;
      setState(() => _items = items);
    } catch (_) {}
  }

  Future<void> _submit() async {
    final String alasan = _alasanController.text.trim();
    if (alasan.isEmpty) {
      _showMessage('Alasan wajib diisi.');
      return;
    }
    if (_selectedLeaderId == null) {
      _showMessage('Pilih SLT pemberi persetujuan terlebih dahulu.');
      return;
    }
    if (!mounted) return;
    setState(() => _isSubmitting = true);
    try {
      await IzinKeluarService.ajukan(
        tanggal: _tanggalString(),
        jamKeluar: _jamString(_jamKeluar),
        jamKembali: _kembaliKeKantor ? _jamString(_jamKembali) : null,
        kembaliKeKantor: _kembaliKeKantor,
        kategori: _kategori,
        alasan: alasan,
        leaderUserId: _selectedLeaderId!,
      );
      if (!mounted) return;
      _alasanController.clear();
      _showMessage('Pengajuan izin keluar berhasil dikirim.');
      await _fetchData();
    } on IzinKeluarException catch (e) {
      if (mounted) _showMessage(e.message);
    } catch (_) {
      if (mounted) _showMessage('Gagal terhubung ke server.');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  String _tanggalString() {
    return '${_tanggal.year}-'
        '${_tanggal.month.toString().padLeft(2, '0')}-'
        '${_tanggal.day.toString().padLeft(2, '0')}';
  }

  String _jamString(TimeOfDay time) {
    return '${time.hour.toString().padLeft(2, '0')}:'
        '${time.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _pilihTanggal() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _tanggal,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) setState(() => _tanggal = picked);
  }

  Future<void> _pilihJam(bool keluar) async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: keluar ? _jamKeluar : _jamKembali,
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (keluar) {
        _jamKeluar = picked;
      } else {
        _jamKembali = picked;
      }
    });
  }

  String _statusLabel(String status) {
    final String value = status.trim().toLowerCase();
    if (value == '2' ||
        value == 'disetujui' ||
        value == 'approved' ||
        value == 'approve') {
      return 'Disetujui';
    }
    if (value == '3' ||
        value == 'ditolak' ||
        value == 'rejected' ||
        value == 'reject') {
      return 'Ditolak';
    }
    return 'Menunggu';
  }

  Map<String, int> _ringkasanStatus() {
    int menunggu = 0;
    int disetujui = 0;
    int ditolak = 0;

    for (final IzinKeluarItem item in _items) {
      switch (_statusLabel(item.status)) {
        case 'Menunggu':
          menunggu++;
          break;
        case 'Disetujui':
          disetujui++;
          break;
        case 'Ditolak':
          ditolak++;
          break;
      }
    }

    return <String, int>{
      'menunggu': menunggu,
      'disetujui': disetujui,
      'ditolak': ditolak,
    };
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final Map<String, int> ringkasan = _ringkasanStatus();
    final int totalPengajuan =
        (ringkasan['menunggu'] ?? 0) +
        (ringkasan['disetujui'] ?? 0) +
        (ringkasan['ditolak'] ?? 0);
    final Widget content = AppRefreshIndicator(
      onRefresh: _fetchData,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
        children: <Widget>[
          const Text(
            'Pengajuan Izin Keluar',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Ajukan izin keluar dan pantau status persetujuannya.',
            style: TextStyle(
              fontSize: 13.5,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 20),
          _StatusSummary(
            menunggu: ringkasan['menunggu'] ?? 0,
            disetujui: ringkasan['disetujui'] ?? 0,
            ditolak: ringkasan['ditolak'] ?? 0,
            totalPengajuan: totalPengajuan,
          ),
          const SizedBox(height: 16),
          _buildForm(),
        ],
      ),
    );

    if (widget.embedded) return content;

    return Scaffold(
      appBar: GlassAppBar(title: const Text('Izin Keluar')),
      body: SafeArea(top: false, child: content),
    );
  }

  Widget _buildForm() {
    return SectionCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const Text(
            'Pengajuan Izin Keluar',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<int>(
            key: ValueKey<int>(_leaderFieldToken),
            initialValue: _selectedLeaderId,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Pilih SLT Pemberi Persetujuan',
            ),
            hint: _isLoadingLeaders
                ? const Text('Memuat SLT...')
                : const Text('Pilih SLT'),
            items: _leaders
                .map(
                  (LeaveLeader leader) => DropdownMenuItem<int>(
                    value: leader.userId,
                    child: Text(
                      leader.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                )
                .toList(),
            validator: (int? value) =>
                value == null ? 'SLT wajib dipilih' : null,
            onChanged: (int? value) {
              setState(() => _selectedLeaderId = value);
            },
          ),
          if (!_isLoadingLeaders && _leaders.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      _leaderError ?? 'Daftar SLT belum tersedia atau gagal dimuat.',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.danger,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _fetchLeaders,
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: const Text('Muat Ulang'),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: const Size(0, 32),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 12),
          _buildPicker(
            label: 'Tanggal',
            value: _tanggalString(),
            icon: Icons.calendar_today_outlined,
            onTap: _pilihTanggal,
          ),
          const SizedBox(height: 12),
          _buildPicker(
            label: 'Jam Keluar',
            value: _jamString(_jamKeluar),
            icon: Icons.logout_rounded,
            onTap: () => _pilihJam(true),
          ),
          const SizedBox(height: 12),
          Material(
            color: Colors.transparent,
            child: SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Kembali ke kantor setelah selesai',
                style: TextStyle(fontSize: 13.5, color: AppColors.textPrimary),
              ),
              value: _kembaliKeKantor,
              activeThumbColor: AppColors.primary,
              onChanged: (bool value) =>
                  setState(() => _kembaliKeKantor = value),
            ),
          ),
          if (_kembaliKeKantor) ...<Widget>[
            const SizedBox(height: 4),
            _buildPicker(
              label: 'Estimasi Jam Kembali',
              value: _jamString(_jamKembali),
              icon: Icons.login_rounded,
              onTap: () => _pilihJam(false),
            ),
          ],
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            initialValue: _kategori,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Kategori'),
            items: _kategoriList
                .map(
                  (String value) => DropdownMenuItem<String>(
                    value: value,
                    child: Text(value),
                  ),
                )
                .toList(),
            onChanged: (String? value) {
              if (value != null) setState(() => _kategori = value);
            },
          ),
          const SizedBox(height: 16),
          AppTextField(
            label: 'Alasan / Keterangan',
            hint: 'Tulis alasan izin keluar',
            controller: _alasanController,
            maxLines: 3,
            prefixIcon: Icons.notes_rounded,
          ),
          const SizedBox(height: 18),
          PrimaryButton(
            label: _isSubmitting ? 'Mengirim...' : 'Kirim Pengajuan Izin Keluar',
            icon: Icons.send_rounded,
            isLoading: _isSubmitting,
            onPressed: _isSubmitting ? null : _submit,
          ),
        ],
      ),
    );
  }

  Widget _buildPicker({
    required String label,
    required String value,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: InputDecorator(
        decoration: InputDecoration(labelText: label),
        child: Row(
          children: <Widget>[
            Icon(icon, size: 18, color: AppColors.primary),
            const SizedBox(width: 10),
            Text(
              value,
              style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

}

class _StatusSummary extends StatelessWidget {
  const _StatusSummary({
    required this.menunggu,
    required this.disetujui,
    required this.ditolak,
    required this.totalPengajuan,
  });

  final int menunggu;
  final int disetujui;
  final int ditolak;
  final int totalPengajuan;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              const Text(
                'Status Pengajuan',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.pending.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: AppColors.pending.withValues(alpha: 0.45),
                  ),
                ),
                child: Text(
                  'Total: $totalPengajuan',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _StatusCount(
                  label: 'Menunggu',
                  count: menunggu,
                  color: AppColors.pending,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _StatusCount(
                  label: 'Disetujui',
                  count: disetujui,
                  color: AppColors.success,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _StatusCount(
                  label: 'Ditolak',
                  count: ditolak,
                  color: AppColors.danger,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatusCount extends StatelessWidget {
  const _StatusCount({
    required this.label,
    required this.count,
    required this.color,
  });

  final String label;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            count.toString(),
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
