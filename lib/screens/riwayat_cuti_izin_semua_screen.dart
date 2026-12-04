import 'package:flutter/material.dart';

import '../services/company_option_service.dart';
import '../services/izin_keluar_service.dart';
import '../services/pengajuan_kategori_service.dart';
import '../services/riwayat_cuti_service.dart';
import '../theme/app_theme.dart';
import '../widgets/glass_app_bar.dart';
import '../widgets/section_card.dart';
import '../widgets/riwayat_news_card.dart';
import 'riwayat_detail_screen.dart';

class RiwayatCutiIzinSemuaScreen extends StatefulWidget {
  const RiwayatCutiIzinSemuaScreen({
    super.key,
    this.cutiLoader,
    this.izinLoader,
  });

  final Future<List<RiwayatCutiItem>> Function()? cutiLoader;
  final Future<List<IzinKeluarItem>> Function()? izinLoader;

  @override
  State<RiwayatCutiIzinSemuaScreen> createState() =>
      _RiwayatCutiIzinSemuaScreenState();
}

class _RiwayatCutiIzinSemuaScreenState
    extends State<RiwayatCutiIzinSemuaScreen> {
  final TextEditingController _searchController = TextEditingController();

  DateTime? _tanggal;
  String? _selectedFilterType;
  String _tipeCuti = 'Semua Tipe Cuti';
  String _tipeIzin = 'Semua Tipe Izin';
  bool _modeHistory = false;
  bool _isLoading = true;
  String? _error;
  List<_SemuaItem> _items = const <_SemuaItem>[];
  List<String> _daftarCuti = const <String>[];
  List<String> _daftarIzin = const <String>[];

  @override
  void initState() {
    super.initState();
    CompanyOptionService.revision.addListener(_onOptionsChanged);
    _fetch();
    _muatKategori();
  }

  @override
  void dispose() {
    CompanyOptionService.revision.removeListener(_onOptionsChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _onOptionsChanged() => _muatKategori();

  Future<void> _muatKategori() async {
    final List<List<String>> hasil = await Future.wait<List<String>>(
      <Future<List<String>>>[
        PengajuanKategoriService.cutiDenganSemua(),
        PengajuanKategoriService.izinDenganSemua(),
      ],
    );
    if (!mounted) return;
    setState(() {
      _daftarCuti = hasil[0];
      _daftarIzin = hasil[1];
    });
  }

  Future<void> _fetch() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final Future<List<RiwayatCutiItem>> cutiFuture =
          (widget.cutiLoader ??
          (() => RiwayatCutiService.fetch(scope: 'all')))();
      final Future<List<IzinKeluarItem>> izinFuture =
          (widget.izinLoader ??
          (() => IzinKeluarService.fetch(scope: 'all')))();
      final List<dynamic> results = await Future.wait<dynamic>(
        <Future<dynamic>>[cutiFuture, izinFuture],
      );
      final List<_SemuaItem> merged = <_SemuaItem>[
        ...(results[0] as List<RiwayatCutiItem>).map(_dariCuti),
        ...(results[1] as List<IzinKeluarItem>).map(_dariIzin),
      ]..sort((_SemuaItem a, _SemuaItem b) => b.urutan.compareTo(a.urutan));
      if (!mounted) return;
      setState(() {
        _items = merged;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Gagal memuat riwayat cuti & izin keluar';
        _isLoading = false;
      });
    }
  }

  _SemuaItem _dariCuti(RiwayatCutiItem item) => _SemuaItem(
    jenis: 'Cuti',
    judul: item.type,
    namaKaryawan: item.employeeName,
    departemen: item.department,
    status: _statusLabel(item.status),
    tanggal: _parseTanggal(item.leavFrom) ?? _parseTanggal(item.createdAt),
    kategori: item.category,
    alasan: item.alasan,
        tujuan: item.targetLeaderName,
        keputusan: item.approvedByName,
        catatan: item.catatanLeader,
    urutan:
        DateTime.tryParse(item.createdAt) ??
        _parseTanggal(item.leavFrom) ??
        DateTime.fromMillisecondsSinceEpoch(0),
  );

  _SemuaItem _dariIzin(IzinKeluarItem item) => _SemuaItem(
    jenis: 'Izin Keluar',
    judul: item.kategori,
    namaKaryawan: item.namaKaryawan,
    departemen: '',
    status: _statusLabel(item.status),
    tanggal: _parseTanggal(item.tanggal) ?? _parseTanggal(item.createdAt),
    kategori: item.kategori,
    alasan: item.alasan,
        tujuan: item.targetLeaderName,
        keputusan: item.approvedByName,
        catatan: item.catatanHr,
    urutan:
        DateTime.tryParse(item.createdAt) ??
        _parseTanggal(item.tanggal) ??
        DateTime.fromMillisecondsSinceEpoch(0),
  );

  static DateTime? _parseTanggal(String value) {
    final String text = value.trim();
    if (text.isEmpty || text == '-') return null;
    final DateTime? iso = DateTime.tryParse(text);
    if (iso != null) return DateTime(iso.year, iso.month, iso.day);
    final List<String> parts = text.split(RegExp(r'[-/]'));
    if (parts.length < 3) return null;
    final int? a = int.tryParse(parts[0].trim());
    final int? b = int.tryParse(parts[1].trim());
    final int? c = int.tryParse(parts[2].trim());
    if (a == null || b == null || c == null) return null;
    if (parts[0].trim().length == 4) {
      return _tanggalAman(a, b, c);
    }
    return _tanggalAman(c, b, a);
  }

  static DateTime? _tanggalAman(int tahun, int bulan, int hari) {
    if (bulan < 1 || bulan > 12 || hari < 1 || hari > 31) return null;
    return DateTime(tahun, bulan, hari);
  }

  static String _formatTanggal(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}/'
      '${date.year}';

  static String _statusLabel(String status) {
    final String value = status.trim().toLowerCase();
    if (value == '2' ||
        value == 'approved' ||
        value == 'approve' ||
        value == 'disetujui') {
      return 'Disetujui';
    }
    if (value == '3' ||
        value == 'rejected' ||
        value == 'reject' ||
        value == 'ditolak') {
      return 'Ditolak';
    }
    return 'Menunggu';
  }

  static Color _statusColor(String status) {
    switch (status) {
      case 'Disetujui':
        return AppColors.success;
      case 'Ditolak':
        return AppColors.danger;
      default:
        return AppColors.pending;
    }
  }

  Future<void> _pickTanggal() async {
    final DateTime now = DateTime.now();
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _tanggal ?? now,
      firstDate: DateTime(2025),
      lastDate: DateTime(2027, 12, 31),
      helpText: 'Pilih tanggal riwayat',
    );
    if (picked == null || !mounted) return;
    setState(() => _tanggal = DateTime(picked.year, picked.month, picked.day));
  }

  void _resetFilterTanggal() {
    setState(() => _tanggal = null);
  }

  void _pilihJenis(String value) {
    setState(() {
      _selectedFilterType = _selectedFilterType == value ? null : value;
      if (value == 'cuti') _tipeCuti = 'Semua Tipe Cuti';
      if (value == 'izin') _tipeIzin = 'Semua Tipe Izin';
    });
  }

  bool _cocokTanggal(_SemuaItem item) {
    if (_tanggal == null) return true;
    final DateTime? tanggal = item.tanggal;
    if (tanggal == null) return false;
    return tanggal.year == _tanggal!.year &&
        tanggal.month == _tanggal!.month &&
        tanggal.day == _tanggal!.day;
  }

  bool _cocokPencarian(_SemuaItem item) {
    final String kata = _searchController.text.trim().toLowerCase();
    if (kata.isEmpty) return true;
    return <String>[
      item.namaKaryawan,
      item.judul,
      item.kategori,
      item.alasan,
      item.departemen,
    ].any((String value) => value.toLowerCase().contains(kata));
  }

  List<_SemuaItem> get _terfilter => _items.where((_SemuaItem item) {
    if (!_cocokTanggal(item) || !_cocokPencarian(item)) return false;
    if (_selectedFilterType == 'cuti') {
      if (item.jenis != 'Cuti') return false;
      if (_tipeCuti != 'Semua Tipe Cuti' && item.kategori != _tipeCuti) {
        return false;
      }
    } else if (_selectedFilterType == 'izin') {
      if (item.jenis != 'Izin Keluar') return false;
      if (_tipeIzin != 'Semua Tipe Izin' && item.kategori != _tipeIzin) {
        return false;
      }
    }
    return true;
  }).toList();

  @override
  Widget build(BuildContext context) {
    final List<_SemuaItem> terfilter = _terfilter;
    final List<_SemuaItem> tampil = _modeHistory
        ? terfilter
        : terfilter.take(10).toList();

    return Scaffold(
      appBar: GlassAppBar(
        title: Text(
          _modeHistory
              ? 'History Riwayat Cuti & Izin Keluar'
              : 'Riwayat Cuti & Izin Keluar',
        ),
      ),
      body: SafeArea(
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: <Widget>[
            _buildFilterTanggal(),
            const SizedBox(height: 12),
            _buildFilterJenis(),
            const SizedBox(height: 16),
            if (_isLoading)
              const SectionCard(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 28),
                  child: Center(child: CircularProgressIndicator()),
                ),
              )
            else if (_error != null)
              SectionCard(
                child: Column(
                  children: <Widget>[
                    Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _fetch,
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: const Text('Coba lagi'),
                    ),
                  ],
                ),
              )
            else if (tampil.isEmpty)
              const SectionCard(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 26),
                  child: Center(
                    child: Text(
                      'Belum ada riwayat yang cocok',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ),
              )
            else
              ...tampil.map(
                (_SemuaItem item) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _buildItem(item),
                ),
              ),
            if (!_modeHistory) ...<Widget>[
              const SizedBox(height: 4),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => setState(() => _modeHistory = true),
                  icon: const Icon(Icons.history_rounded, size: 18),
                  label: const Text('History'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
            ] else
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () => setState(() => _modeHistory = false),
                  icon: const Icon(Icons.arrow_back_rounded, size: 16),
                  label: const Text('Kembali ke 10 terbaru'),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterTanggal() {
    return SectionCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const Text(
            'Filter Tanggal',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _pickTanggal,
                  icon: const Icon(Icons.date_range_rounded, size: 17),
                  label: Text(
                    _tanggal == null
                        ? 'Pilih Tanggal'
                        : _formatTanggal(_tanggal!),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Reset filter tanggal',
                onPressed: _resetFilterTanggal,
                icon: const Icon(Icons.restart_alt_rounded),
                color: AppColors.textSecondary,
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _searchController,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: 'Cari nama / judul / alasan',
              hintText: 'Cari riwayat cuti atau izin keluar...',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _searchController.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Bersihkan pencarian',
                      onPressed: () {
                        _searchController.clear();
                        setState(() {});
                      },
                      icon: const Icon(Icons.close_rounded),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterJenis() {
    final List<String> cutiItems = _daftarCuti.isEmpty
        ? <String>['Semua Tipe Cuti']
        : _daftarCuti;
    final List<String> izinItems = _daftarIzin.isEmpty
        ? <String>['Semua Tipe Izin']
        : _daftarIzin;
    return SectionCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: _tombolJenis(
                  label: 'Riwayat Cuti',
                  value: 'cuti',
                  selected: _selectedFilterType == 'cuti',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _tombolJenis(
                  label: 'Riwayat Izin Keluar',
                  value: 'izin',
                  selected: _selectedFilterType == 'izin',
                ),
              ),
            ],
          ),
          if (_selectedFilterType == 'cuti') ...<Widget>[
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: cutiItems.contains(_tipeCuti)
                  ? _tipeCuti
                  : cutiItems.first,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Tipe Cuti'),
              items: cutiItems
                  .map(
                    (String value) => DropdownMenuItem<String>(
                      value: value,
                      child: Text(value, overflow: TextOverflow.ellipsis),
                    ),
                  )
                  .toList(),
              onChanged: (String? value) {
                if (value == null) return;
                setState(() => _tipeCuti = value);
              },
            ),
          ],
          if (_selectedFilterType == 'izin') ...<Widget>[
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: izinItems.contains(_tipeIzin)
                  ? _tipeIzin
                  : izinItems.first,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Tipe Izin Keluar'),
              items: izinItems
                  .map(
                    (String value) => DropdownMenuItem<String>(
                      value: value,
                      child: Text(value, overflow: TextOverflow.ellipsis),
                    ),
                  )
                  .toList(),
              onChanged: (String? value) {
                if (value == null) return;
                setState(() => _tipeIzin = value);
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _tombolJenis({
    required String label,
    required String value,
    required bool selected,
  }) {
    return SizedBox(
      height: 44,
      child: ElevatedButton(
        onPressed: () => _pilihJenis(value),
        style: ElevatedButton.styleFrom(
          backgroundColor: selected ? AppColors.primary : AppColors.surface,
          foregroundColor: selected ? Colors.white : AppColors.primary,
          elevation: selected ? 2 : 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(
              color: AppColors.primary.withValues(alpha: selected ? 0 : 0.32),
            ),
          ),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }

  Widget _buildItem(_SemuaItem item) {
    final Color statusColor = _statusColor(item.status);
    final String dateLabel = item.tanggal != null
        ? _formatTanggal(item.tanggal!)
        : '-';
    final String subtitle = item.alasan.isNotEmpty
        ? item.alasan
        : (item.departemen.isNotEmpty
              ? 'Departemen: ${item.departemen}'
              : item.judul);
    final String ditujukanKe = item.tujuan.isNotEmpty ? item.tujuan : '-';
    final String author = item.namaKaryawan.isNotEmpty
        ? '${item.namaKaryawan} • Ditujukan ke $ditujukanKe'
        : 'Ditujukan ke $ditujukanKe';
    return RiwayatNewsCard(
      category: item.jenis.toUpperCase(),
      title: item.judul,
      subtitle: subtitle,
      dateLabel: dateLabel,
      statusLabel: item.status,
      statusColor: statusColor,
      author: author,
      authorIcon: Icons.person_outline_rounded,
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => RiwayatDetailScreen(
              title: item.judul,
              category: item.jenis,
              dateLabel: dateLabel,
              statusLabel: item.status,
              statusColor: statusColor,
              author: 'Ditujukan ke $ditujukanKe',
              authorIcon: Icons.person_outline_rounded,
              description: item.alasan,
              showStatusBadge: false,
              processStatus: item.status,
              processReason: item.catatan,
              items: <RiwayatDetailItem>[
                if (item.namaKaryawan.isNotEmpty)
                  RiwayatDetailItem(
                    label: 'Karyawan',
                    value: item.namaKaryawan,
                  ),
                if (item.departemen.isNotEmpty)
                  RiwayatDetailItem(
                    label: 'Departemen',
                    value: item.departemen,
                  ),
                if (item.kategori.isNotEmpty)
                  RiwayatDetailItem(label: 'Kategori', value: item.kategori),
                RiwayatDetailItem(label: 'Ditujukan Ke', value: ditujukanKe),
                if (item.keputusan.isNotEmpty)
                  RiwayatDetailItem(
                    label: 'Keputusan Oleh',
                    value: item.keputusan,
                  ),
                if (item.tanggal != null)
                  RiwayatDetailItem(label: 'Tanggal', value: dateLabel),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SemuaItem {
  const _SemuaItem({
    required this.jenis,
    required this.judul,
    required this.namaKaryawan,
    required this.departemen,
    required this.status,
    required this.kategori,
    required this.alasan,
    required this.urutan,
    this.tujuan = '',
    this.keputusan = '',
    this.catatan = '',
    this.tanggal,
  });

  final String jenis;
  final String judul;
  final String namaKaryawan;
  final String departemen;
  final String status;
  final String kategori;
  final String alasan;
  final DateTime urutan;
  final String tujuan;
  final String keputusan;
  final String catatan;
  final DateTime? tanggal;
}
