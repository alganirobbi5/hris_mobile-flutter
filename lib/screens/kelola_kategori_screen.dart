import 'package:flutter/material.dart';

import '../services/pengajuan_kategori_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_toast.dart';
import '../widgets/glass_app_bar.dart';
import '../widgets/primary_button.dart';

class KelolaKategoriScreen extends StatefulWidget {
  const KelolaKategoriScreen({super.key});

  @override
  State<KelolaKategoriScreen> createState() => _KelolaKategoriScreenState();
}

class _KelolaKategoriScreenState extends State<KelolaKategoriScreen> {
  final TextEditingController _controller = TextEditingController();
  static const List<String> _tabLabels = <String>[
    'Tipe Request',
    'Kategori Cuti',
    'Kategori Izin Keluar',
  ];

  int _tab = 0;
  List<String> _requestTypes = const <String>[];
  List<String> _cuti = const <String>[];
  List<String> _izin = const <String>[];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _muat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _muat() async {
    final List<List<String>> hasil = await Future.wait<List<String>>(
      <Future<List<String>>>[
        PengajuanKategoriService.requestTypes(),
        PengajuanKategoriService.cuti(),
        PengajuanKategoriService.izin(),
      ],
    );
    if (!mounted) return;
    setState(() {
      _requestTypes = hasil[0];
      _cuti = hasil[1];
      _izin = hasil[2];
      _isLoading = false;
    });
  }

  List<String> get _aktif => switch (_tab) {
        0 => _requestTypes,
        1 => _cuti,
        _ => _izin,
      };

  Future<void> _tambah() async {
    final String teks = _controller.text.trim();
    if (teks.isEmpty) {
      AppToast.warning('Kategori wajib diisi.');
      return;
    }
    if (_aktif.any((String value) => value.toLowerCase() == teks.toLowerCase())) {
      AppToast.warning('Kategori sudah ada.');
      return;
    }
    try {
      switch (_tab) {
        case 0:
          await PengajuanKategoriService.tambahRequestType(teks);
        case 1:
          await PengajuanKategoriService.tambahCuti(teks);
        default:
          await PengajuanKategoriService.tambahIzin(teks);
      }
      if (!mounted) return;
      _controller.clear();
      await _muat();
      if (!mounted) return;
      AppToast.success('Kategori ditambahkan.');
    } catch (_) {
      if (!mounted) return;
      AppToast.error('Gagal menambah kategori.');
    }
  }

  Future<void> _hapus(int index) async {
    if (_aktif.length <= 1) {
      AppToast.warning('Minimal satu kategori harus tersisa.');
      return;
    }
    final String teks = _aktif[index];
    try {
      switch (_tab) {
        case 0:
          await PengajuanKategoriService.hapusRequestType(teks);
        case 1:
          await PengajuanKategoriService.hapusCuti(teks);
        default:
          await PengajuanKategoriService.hapusIzin(teks);
      }
      await _muat();
      if (!mounted) return;
      AppToast.success('Kategori dihapus.');
    } catch (_) {
      if (!mounted) return;
      AppToast.error('Gagal menghapus kategori.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const GlassAppBar(
        title: Text('Kelola Kategori Pengajuan'),
      ),
      body: SafeArea(
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: <Widget>[
            const Text(
              'Atur daftar kategori yang tersedia saat karyawan mengajukan tiket, cuti, dan izin keluar.',
              style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: List<Widget>.generate(
                _tabLabels.length,
                (int index) => ChoiceChip(
                  label: Text(_tabLabels[index]),
                  selected: _tab == index,
                  onSelected: (bool selected) {
                    if (!selected) return;
                    setState(() {
                      _tab = index;
                      _controller.clear();
                    });
                  },
                ),
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _controller,
              decoration: InputDecoration(
                labelText: 'Kategori Baru (${_tabLabels[_tab]})',
                prefixIcon: const Icon(Icons.add_rounded),
              ),
              onSubmitted: (_) => _tambah(),
            ),
            const SizedBox(height: 10),
            PrimaryButton(
              label: 'Tambah Kategori',
              icon: Icons.add_rounded,
              onPressed: _isLoading ? null : _tambah,
            ),
            const SizedBox(height: 18),
            Text(
              'Daftar ${_tabLabels[_tab]}',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            if (_isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: CircularProgressIndicator()),
              )
            else
              ..._aktif.asMap().entries.map(
                    (MapEntry<int, String> entry) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.field,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                entry.value,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Hapus kategori',
                              onPressed: () => _hapus(entry.key),
                              icon: const Icon(Icons.delete_outline_rounded),
                              color: AppColors.danger,
                              visualDensity: VisualDensity.compact,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
          ],
        ),
      ),
    );
  }
}
