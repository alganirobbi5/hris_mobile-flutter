import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../services/app_session.dart';
import '../services/pengumuman_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_refresh_indicator.dart';
import '../widgets/glass_app_bar.dart';
import '../widgets/pengumuman_item_card.dart';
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

  bool _isLoading = true;
  String? _error;
  String _roleUser = '';
  List<PengumumanItem> _daftar = const <PengumumanItem>[];

  http.Client get _httpClient {
    if (widget.httpClient != null) return widget.httpClient!;
    return _ownedClient ??= http.Client();
  }

  @override
  void initState() {
    super.initState();
    PengumumanService.perubahan.addListener(_onPerubahan);
    _muatAwal();
  }

  void _onPerubahan() {
    if (!mounted) return;
    _fetch();
  }

  @override
  void dispose() {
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
          pembuat: item.pembuatLabel,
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
                  children: [
                    const Expanded(
                      child: Text(
                        'Semua Pengumuman',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    if (!_isLoading && _error == null)
                      Text(
                        '${_daftar.length} data',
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
    );
  }

  Widget _buildList() {
    if (_isLoading) {
      return const SectionCard(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 32),
          child: Center(child: CircularProgressIndicator()),
        ),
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

    if (_daftar.isEmpty) {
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

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _daftar.length,
      itemBuilder: (BuildContext context, int index) {
        final PengumumanItem item = _daftar[index];
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: PengumumanItemCard(
            item: item,
            isHr: _roleUser == 'hr',
            onTap: () => _bukaDetail(item),
            onEdit: item.id != null ? () => _edit(item) : null,
          ),
        );
      },
    );
  }
}
