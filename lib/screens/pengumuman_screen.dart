import 'dart:convert';

import 'package:flutter/material.dart';

import '../widgets/glass_app_bar.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

import '../config/api_config.dart';
import '../services/app_session.dart';
import '../services/pengumuman_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_refresh_indicator.dart';
import '../widgets/app_toast.dart';
import 'detail_pengumuman_screen.dart';
import 'main_screen.dart';
import 'riwayat_pengumuman_screen.dart';
import 'tambah_pengumuman_screen.dart';
import '../widgets/pengumuman_news_card.dart';
import '../widgets/section_card.dart';

class PengumumanScreen extends StatefulWidget {
  const PengumumanScreen({super.key, this.httpClient});

  final http.Client? httpClient;

  @override
  State<PengumumanScreen> createState() => _PengumumanScreenState();
}

class _PengumumanScreenState extends State<PengumumanScreen> {
  http.Client? _ownedClient;

  http.Client get _httpClient {
    if (widget.httpClient != null) return widget.httpClient!;
    return _ownedClient ??= http.Client();
  }

  bool _isLoading = true;
  bool _isBackgroundRefreshing = false;
  String? _error;
  String _roleUser = '';
  List<PengumumanItem> _daftarPengumuman = const <PengumumanItem>[];

  bool get _isHr =>
      _roleUser == 'hr' || _roleUser == 'admin' || _roleUser == 'super_admin';

  @override
  void initState() {
    super.initState();
    PengumumanService.perubahan.addListener(_onPerubahan);
    _muatAwal();
  }

  void _onPerubahan() {
    if (!mounted) return;
    _fetchPengumuman(silent: _daftarPengumuman.isNotEmpty);
  }

  @override
  void dispose() {
    PengumumanService.perubahan.removeListener(_onPerubahan);
    _ownedClient?.close();
    super.dispose();
  }

  Future<void> _muatAwal() async {
    await _loadRole();
    await _muatCacheLaluRefresh();
  }

  Future<void> _muatCacheLaluRefresh() async {
    final List<PengumumanItem>? cache = await PengumumanService.readCache();
    if (!mounted) return;
    if (cache != null) {
      setState(() {
        _daftarPengumuman = cache;
        _isLoading = false;
        _error = null;
      });
      await _fetchPengumuman(silent: true);
      return;
    }
    await _fetchPengumuman();
  }

  Future<void> _loadRole() async {
    try {
      final String? role = await AppSession.resolveRole();
      if (!mounted) return;
      setState(() {
        _roleUser = (role ?? '').trim().toLowerCase();
      });
    } catch (_) {
      // Abaikan kegagalan membaca preferensi; tombol HR tetap tersembunyi.
    }
  }

  Future<void> _bukaTambahPengumuman() async {
    final bool? berhasil = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (BuildContext context) => const TambahPengumumanScreen(),
      ),
    );
    if (!mounted) return;
    if (berhasil == true) {
      MainScreen.pindahKePengumuman(context);
      await _fetchPengumuman();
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
          targetPenerima: item.targetLabel,
          item: item,
        ),
      ),
    );
  }

  Future<void> _bukaRiwayat() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const RiwayatPengumumanScreen(),
      ),
    );
    if (!mounted) return;
    await _fetchPengumuman();
  }

  Future<void> _editPengumuman(PengumumanItem item) async {
    if (item.id == null) return;
    final bool? berhasil = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => TambahPengumumanScreen(
          id: item.id,
          judulAwal: item.judul,
          isiAwal: item.isi,
          lampiranAwal: item.lampiran,
          namaLampiranAwal: item.namaLampiran,
          nomorAwal: item.nomor,
          targetModeAwal: item.targetType ?? item.targetPenerima,
          targetDivisionIdAwal: item.targetDivisionId,
          targetEmployeeIdsAwal: item.targetEmployeeIds,
        ),
      ),
    );
    if (!mounted) return;
    if (berhasil == true) {
      MainScreen.pindahKePengumuman(context);
      await _fetchPengumuman();
    }
  }

  Future<void> _hapusPengumuman(PengumumanItem item) async {
    if (item.id == null) return;
    final bool? yakin = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('Hapus pengumuman?'),
        content: const Text('Pengumuman ini akan dihapus permanen.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (yakin != true) return;

    bool serverBerhasil = false;
    try {
      final String? token = await AppSession.resolveToken();

      final http.Response response = await http
          .post(
            Uri.parse('${ApiConfig.baseUrl}/hapus_pengumuman.php'),
            headers: ApiConfig.authHeaders(token),
            body: jsonEncode(<String, dynamic>{'id': item.id}),
          )
          .timeout(const Duration(seconds: 12));
      serverBerhasil = response.statusCode == 200;
    } catch (_) {}

    if (!mounted) return;
    final String message = serverBerhasil
        ? 'Pengumuman berhasil dihapus.'
        : 'Pengumuman dihapus di perangkat ini.';
    AppToast.show(message, type: AppToast.typeFromMessage(message));
    await _fetchPengumuman();
  }

  Future<void> _fetchPengumuman({bool silent = false}) async {
    if (_isBackgroundRefreshing) return;
    _isBackgroundRefreshing = true;
    if (!silent) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }

    try {
      final List<PengumumanItem> dariServer =
          await PengumumanService.fetch(client: _httpClient);
      if (!mounted) return;
      setState(() {
        _daftarPengumuman = dariServer;
        _isLoading = false;
        _error = null;
      });
    } on PengumumanServiceException catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        if (_daftarPengumuman.isEmpty) _error = e.message;
      });
      if (_daftarPengumuman.isNotEmpty) {
        final String message = e.message;
        AppToast.show(message, type: AppToast.typeFromMessage(message));
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        if (_daftarPengumuman.isEmpty) {
          _error = 'Gagal terhubung ke server. Periksa koneksi lalu coba lagi.';
        }
      });
      if (_daftarPengumuman.isNotEmpty) {
        AppToast.show(
          'Gagal memperbarui pengumuman.',
          type: AppToastType.error,
        );
      }
    } finally {
      _isBackgroundRefreshing = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const GlassAppBar(
        title: Text('Pengumuman'),
        showBackButton: false,
      ),
      body: SafeArea(
        top: false,
        child: AppRefreshIndicator(
          onRefresh: _fetchPengumuman,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  DateFormat('EEEE, d MMMM yyyy', 'id_ID')
                      .format(DateTime.now()),
                  style: const TextStyle(
                    fontSize: 9.5,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                const Divider(height: 1, thickness: 2, color: AppColors.textPrimary),
                const SizedBox(height: 14),
                const Text(
                  'Pengumuman',
                  style: TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.8,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Container(width: 48, height: 3, color: AppColors.textPrimary),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Container(
                      width: 4,
                      height: 16,
                      color: AppColors.textPrimary,
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'SOROTAN BERITA',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.2,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    Padding(
                        padding: const EdgeInsets.only(right: 10),
                        child: InkWell(
                          onTap: _bukaRiwayat,
                          borderRadius: BorderRadius.circular(8),
                          child: const Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Icon(
                                  Icons.history_rounded,
                                  size: 14,
                                  color: AppColors.primary,
                                ),
                                SizedBox(width: 4),
                                Text(
                                  'Riwayat',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    if (!_isLoading && _error == null)
                      Text(
                        '${_daftarPengumuman.length} data',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                _buildList(),
              ],
            ),
          ),
        ),
      ),
      floatingActionButton: _isHr
          ? Padding(
              padding: const EdgeInsets.only(bottom: 84),
              child: FloatingActionButton(
                onPressed: _bukaTambahPengumuman,
                tooltip: 'Buat pengumuman',
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                child: const Icon(Icons.add),
              ),
            )
          : null,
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
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Container(
                    width: 90,
                    height: 12,
                    decoration: BoxDecoration(
                      color: AppColors.border.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    height: 16,
                    decoration: BoxDecoration(
                      color: AppColors.border.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    height: 10,
                    decoration: BoxDecoration(
                      color: AppColors.border.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(6),
                    ),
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
              onPressed: _fetchPengumuman,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Coba lagi'),
            ),
          ],
        ),
      );
    }

    if (_daftarPengumuman.isEmpty) {
      return const SectionCard(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 28),
          child: Center(
            child: Text(
              'Belum ada pengumuman',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
          ),
        ),
      );
    }

    final List<PengumumanItem> tampil = _daftarPengumuman
        .take(PengumumanItem.batasTampilUtama)
        .toList();
    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: tampil.length,
      itemBuilder: (BuildContext context, int index) {
        final PengumumanItem item = tampil[index];
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: PengumumanNewsCard(
            item: item,
            featured: index == 0,
            isHr: _isHr,
            onTap: () => _bukaDetail(item),
            onEdit: item.id != null ? () => _editPengumuman(item) : null,
            onDelete: item.id != null ? () => _hapusPengumuman(item) : null,
          ),
        );
      },
    );
  }
}
