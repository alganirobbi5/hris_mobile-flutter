import 'package:flutter/material.dart';

import '../services/company_option_service.dart';
import '../services/pengajuan_kategori_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_refresh_indicator.dart';
import '../widgets/app_toast.dart';
import '../widgets/glass_app_bar.dart';
import '../widgets/primary_button.dart';

class KelolaKategoriScreen extends StatefulWidget {
  const KelolaKategoriScreen({super.key});

  @override
  State<KelolaKategoriScreen> createState() => _KelolaKategoriScreenState();
}

class _KategoriTab {
  const _KategoriTab({
    required this.label,
    required this.deskripsi,
    required this.icon,
    required this.warna,
  });

  final String label;
  final String deskripsi;
  final IconData icon;
  final Color warna;
}

class _KelolaKategoriScreenState extends State<KelolaKategoriScreen> {
  static const List<_KategoriTab> _tabs = <_KategoriTab>[
    _KategoriTab(
      label: 'Tiket HR',
      deskripsi: 'Dipakai pada form Tiket HR',
      icon: Icons.confirmation_number_outlined,
      warna: AppColors.primary,
    ),
    _KategoriTab(
      label: 'Kategori Cuti',
      deskripsi: 'Dipakai pada form Pengajuan Cuti',
      icon: Icons.beach_access_outlined,
      warna: AppColors.blue,
    ),
    _KategoriTab(
      label: 'Kategori Izin Keluar',
      deskripsi: 'Dipakai pada form Izin Keluar',
      icon: Icons.directions_walk_rounded,
      warna: AppColors.success,
    ),
  ];

  final TextEditingController _controller = TextEditingController();
  final FocusNode _focus = FocusNode();

  int _tab = 0;
  List<String> _requestTypes = const <String>[];
  List<String> _cuti = const <String>[];
  List<String> _izin = const <String>[];
  bool _isLoading = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _muat();
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  _KategoriTab get _tabAktif => _tabs[_tab];

  List<String> get _aktif => switch (_tab) {
        0 => _requestTypes,
        1 => _cuti,
        _ => _izin,
      };

  List<String> _daftarUntuk(int tab) => switch (tab) {
        0 => _requestTypes,
        1 => _cuti,
        _ => _izin,
      };

  Future<void> _muat() async {
    if (mounted) setState(() => _isLoading = true);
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
    setState(() => _isSaving = true);
    try {
      switch (_tab) {
        case 0:
          await PengajuanKategoriService.tambahRequestType(teks);
        case 1:
          await PengajuanKategoriService.tambahCuti(teks);
        default:
          await PengajuanKategoriService.tambahIzin(teks);
      }
      _controller.clear();
      await _muat();
      if (!mounted) return;
      _focus.requestFocus();
      AppToast.success('Kategori ditambahkan.');
    } catch (e) {
      if (!mounted) return;
      AppToast.error(
        e is CompanyOptionException ? e.message : 'Gagal menambah kategori.',
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _hapus(int index) async {
    if (_aktif.length <= 1) {
      AppToast.warning('Minimal satu kategori harus tersisa.');
      return;
    }
    final String teks = _aktif[index];
    final bool? yakin = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Hapus kategori?'),
        content: Text(
          '"$teks" akan dihapus dari ${_tabAktif.label}. '
          'Daftar di halaman terkait ikut menyesuaikan.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (yakin != true || !mounted) return;

    setState(() => _isSaving = true);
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
    } catch (e) {
      if (!mounted) return;
      AppToast.error(
        e is CompanyOptionException ? e.message : 'Gagal menghapus kategori.',
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const GlassAppBar(
        title: Text('Kelola Kategori Pengajuan'),
      ),
      body: SafeArea(
        top: false,
        child: AppRefreshIndicator(
          onRefresh: _muat,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: <Widget>[
              _introCard(),
              const SizedBox(height: 16),
              _tabSelector(),
              const SizedBox(height: 16),
              _tambahCard(),
              const SizedBox(height: 20),
              _daftarHeader(),
              const SizedBox(height: 10),
              if (_isLoading)
                _skeleton()
              else if (_aktif.isEmpty)
                _emptyState()
              else
                ..._aktif.asMap().entries.map(
                      (MapEntry<int, String> entry) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _itemCard(entry.key, entry.value),
                      ),
                    ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _introCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: <Color>[
            AppColors.primary.withValues(alpha: 0.10),
            AppColors.blue.withValues(alpha: 0.06),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.14)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Icon(
              Icons.tune_rounded,
              color: Colors.white,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Atur Kategori Pengajuan',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Perubahan di sini langsung berlaku di halaman '
                  'Pengajuan Cuti, Izin Keluar, dan Tiket HR.',
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.5,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _tabSelector() {
    return Row(
      children: <Widget>[
        for (int index = 0; index < _tabs.length; index++) ...<Widget>[
          if (index > 0) const SizedBox(width: 8),
          Expanded(
            child: _tabButton(
              index: index,
              jumlah: _daftarUntuk(index).length,
            ),
          ),
        ],
      ],
    );
  }

  Widget _tabButton({required int index, required int jumlah}) {
    final _KategoriTab tab = _tabs[index];
    final bool selected = _tab == index;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (_tab == index) return;
        setState(() {
          _tab = index;
          _controller.clear();
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? AppColors.surface : AppColors.field,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? tab.warna : AppColors.border,
            width: selected ? 1.4 : 1,
          ),
          boxShadow: selected
              ? <BoxShadow>[
                  BoxShadow(
                    color: tab.warna.withValues(alpha: 0.12),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Column(
          children: <Widget>[
            Icon(
              tab.icon,
              size: 20,
              color: selected ? tab.warna : AppColors.textSecondary,
            ),
            const SizedBox(height: 5),
            Text(
              tab.label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                height: 1.25,
                fontWeight: FontWeight.w700,
                color: selected ? AppColors.textPrimary : AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
              decoration: BoxDecoration(
                color: (selected ? tab.warna : AppColors.textSecondary)
                    .withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '$jumlah',
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                  color: selected ? tab.warna : AppColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tambahCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(_tabAktif.icon, size: 18, color: _tabAktif.warna),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Tambah ${_tabAktif.label}',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            _tabAktif.deskripsi,
            style: const TextStyle(
              fontSize: 11.5,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            focusNode: _focus,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _tambah(),
            decoration: InputDecoration(
              hintText: 'Nama kategori baru',
              prefixIcon: const Icon(Icons.add_rounded),
              suffixIcon: _controller.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Bersihkan',
                      onPressed: () {
                        _controller.clear();
                        setState(() {});
                      },
                      icon: const Icon(Icons.close_rounded),
                    ),
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 10),
          PrimaryButton(
            label: 'Tambah Kategori',
            icon: Icons.add_rounded,
            isLoading: _isSaving,
            onPressed: _isLoading ? null : _tambah,
          ),
        ],
      ),
    );
  }

  Widget _daftarHeader() {
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            'Daftar ${_tabAktif.label}',
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: _tabAktif.warna.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            '${_aktif.length} kategori',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: _tabAktif.warna,
            ),
          ),
        ),
      ],
    );
  }

  Widget _itemCard(int index, String value) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: _tabAktif.warna.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(_tabAktif.icon, size: 17, color: _tabAktif.warna),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Hapus kategori',
            onPressed: _isSaving ? null : () => _hapus(index),
            icon: const Icon(Icons.delete_outline_rounded, size: 20),
            color: AppColors.danger,
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }

  Widget _skeleton() {
    return Column(
      children: <Widget>[
        for (int i = 0; i < 4; i++)
          Container(
            height: 52,
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: AppColors.field,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
          ),
      ],
    );
  }

  Widget _emptyState() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 20),
      decoration: BoxDecoration(
        color: AppColors.field,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: <Widget>[
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: AppColors.surface,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.border),
            ),
            child: Icon(
              Icons.inbox_outlined,
              size: 25,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Belum ada ${_tabAktif.label.toLowerCase()}',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Tambahkan kategori baru lewat formulir di atas.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}
