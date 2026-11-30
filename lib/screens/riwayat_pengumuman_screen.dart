import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

import '../services/app_session.dart';
import '../services/pengumuman_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_refresh_indicator.dart';
import '../widgets/glass_app_bar.dart';
import '../widgets/pengumuman_news_card.dart';
import '../widgets/section_card.dart';
import 'detail_pengumuman_screen.dart';
import 'tambah_pengumuman_screen.dart';

class RiwayatPengumumanScreen extends StatefulWidget {
  const RiwayatPengumumanScreen({super.key, this.httpClient});

  final http.Client? httpClient;

  @override
  State<RiwayatPengumumanScreen> createState() =>
      _RiwayatPengumumanScreenState();
}

class _RiwayatPengumumanScreenState extends State<RiwayatPengumumanScreen> {
  http.Client? _ownedClient;

  final TextEditingController _searchController = TextEditingController();

  bool _isLoading = true;
  String? _error;
  String _roleUser = '';
  String _query = '';
  DateTime? _tanggalFilter;
  List<PengumumanItem> _daftar = const <PengumumanItem>[];

  http.Client get _httpClient {
    if (widget.httpClient != null) return widget.httpClient!;
    return _ownedClient ??= http.Client();
  }

  List<PengumumanItem> get _daftarTersaring {
    List<PengumumanItem> hasil = _daftar;
    if (_query.isNotEmpty) {
      hasil = hasil.where((PengumumanItem item) {
        final List<String> field = <String>[
          item.judul,
          item.isi,
          item.nomor ?? '',
          item.pembuatTampil ?? '',
          item.tanggal,
          PengumumanItem.formatTanggal(item.tanggal),
        ];
        return field.any(
          (String value) => value.toLowerCase().contains(_query),
        );
      }).toList();
    }
    if (_tanggalFilter != null) {
      hasil = hasil.where((PengumumanItem item) {
        final DateTime? tanggal = PengumumanItem.parseTanggal(item.tanggal);
        return tanggal != null &&
            tanggal.year == _tanggalFilter!.year &&
            tanggal.month == _tanggalFilter!.month &&
            tanggal.day == _tanggalFilter!.day;
      }).toList();
    }
    return hasil;
  }

  Future<void> _pilihTanggal() async {
    final DateTime sekarang = DateTime.now();
    final DateTime? dipilih = await showDatePicker(
      context: context,
      initialDate: _tanggalFilter ?? sekarang,
      firstDate: DateTime(sekarang.year - 5),
      lastDate: DateTime(sekarang.year + 1),
    );
    if (dipilih == null || !mounted) return;
    setState(() {
      _tanggalFilter = DateTime(dipilih.year, dipilih.month, dipilih.day);
    });
  }

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
    PengumumanService.perubahan.addListener(_onPerubahan);
    _muatAwal();
  }

  void _onSearchChanged() {
    if (!mounted) return;
    setState(() => _query = _searchController.text.trim().toLowerCase());
  }

  void _onPerubahan() {
    if (!mounted) return;
    _fetch();
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    PengumumanService.perubahan.removeListener(_onPerubahan);
    _ownedClient?.close();
    super.dispose();
  }

  Future<void> _muatAwal() async {
    try {
      final String? role = await AppSession.resolveRole();
      if (!mounted) return;
      setState(() => _roleUser = (role ?? '').trim().toLowerCase());
    } catch (_) {}
    await _fetch();
  }

  Future<void> _fetch() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final List<PengumumanItem> hasil =
          await PengumumanService.fetch(client: _httpClient);
      if (!mounted) return;
      setState(() {
        _daftar = hasil;
        _isLoading = false;
      });
    } on PengumumanServiceException catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = 'Gagal terhubung ke server';
      });
    }
  }

  Future<void> _bukaDetail(PengumumanItem item) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DetailPengumumanScreen(
          judul: item.judul,
          isi: item.isi,
          tanggal: item.tanggal,
          nomor: item.nomor,
          pembuat: item.pembuatTampil,
          lampiran: item.lampiran,
          namaLampiran: item.namaLampiran,
        ),
      ),
    );
  }

  Future<void> _edit(PengumumanItem item) async {
    if (item.id == null) return;
    final bool? berhasil = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => TambahPengumumanScreen(
          id: item.id,
          judulAwal: item.judul,
          isiAwal: item.isi,
          lampiranAwal: item.lampiran,
          namaLampiranAwal: item.namaLampiran,
        ),
      ),
    );
    if (!mounted || berhasil != true) return;
    await _fetch();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: GlassAppBar(title: const Text('Riwayat Pengumuman')),
      body: SafeArea(
        top: false,
        child: AppRefreshIndicator(
          onRefresh: _fetch,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: <Widget>[
                    const Text(
                      'INTERNAL EDITION',
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 2,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      DateFormat('EEEE, d MMMM yyyy', 'id_ID')
                          .format(DateTime.now()),
                      style: const TextStyle(
                        fontSize: 9.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const Divider(
                  height: 1,
                  thickness: 2,
                  color: AppColors.textPrimary,
                ),
                const SizedBox(height: 14),
                const Text(
                  'Riwayat Pengumuman',
                  style: TextStyle(
                    fontSize: 27,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.7,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Container(width: 48, height: 3, color: AppColors.textPrimary),
                const SizedBox(height: 20),
                Row(
                  children: <Widget>[
                    Container(
                      width: 4,
                      height: 16,
                      color: AppColors.textPrimary,
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'ARSIP BERITA',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.2,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    if (!_isLoading && _error == null)
                      Text(
                        '${_daftarTersaring.length} dari ${_daftar.length}',
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'CARI JUDUL, NOMOR, ATAU PEMBUAT...',
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      size: 18,
                      color: AppColors.textPrimary,
                    ),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Hapus filter',
                            icon: const Icon(Icons.close_rounded, size: 18),
                            onPressed: () => _searchController.clear(),
                          ),
                    border: const OutlineInputBorder(
                      borderRadius: BorderRadius.circular(4),
                      borderSide: BorderSide(color: AppColors.border),
                    ),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    OutlinedButton.icon(
                      onPressed: _pilihTanggal,
                      icon: const Icon(Icons.date_range_rounded, size: 16),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.textPrimary,
                        side: const BorderSide(color: AppColors.border),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      label: Text(
                        _tanggalFilter == null
                            ? 'FILTER TANGGAL'
                            : 'TANGGAL: ${DateFormat('d MMM yyyy', 'id_ID').format(_tanggalFilter!).toUpperCase()}',
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                    if (_tanggalFilter != null)
                      IconButton(
                        tooltip: 'Hapus filter tanggal',
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: () =>
                            setState(() => _tanggalFilter = null),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                _buildList(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildList() {
    if (_isLoading) {
      return Column(
        children: <Widget>[
          for (int i = 0; i < 3; i++)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surface,
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Container(width: 90, height: 12, color: AppColors.border),
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    height: 16,
                    color: AppColors.border,
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    height: 10,
                    color: AppColors.border,
                  ),
                ],
              ),
            ),
        ],
      );
    }

    if (_error != null) {
      return SectionCard(
        child: Column(
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              size: 32,
              color: AppColors.textSecondary,
            ),
            const SizedBox(height: 10),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 12),
            TextButton.icon(
              onPressed: _fetch,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Coba lagi'),
            ),
          ],
        ),
      );
    }

    if (_daftarTersaring.isEmpty) {
      return SectionCard(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 28),
          child: Center(
            child: Text(
              _daftar.isEmpty
                  ? 'Belum ada pengumuman'
                  : 'Tidak ada pengumuman yang cocok',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ),
      );
    }

    final List<PengumumanItem> daftar = _daftarTersaring;
    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: daftar.length,
      itemBuilder: (BuildContext context, int index) {
        final PengumumanItem item = daftar[index];
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: PengumumanNewsCard(
            item: item,
            isHr: _roleUser == 'hr',
            onTap: () => _bukaDetail(item),
            onEdit: item.id != null ? () => _edit(item) : null,
            featured: false,
          ),
        );
      },
    );
  }
}
