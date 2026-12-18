import 'package:flutter/material.dart';

import '../services/employee_service.dart';
import '../services/karyawan_service.dart';
import '../theme/app_theme.dart';
import '../widgets/animated_empty_state.dart';
import '../widgets/app_toast.dart';
import '../widgets/glass_app_bar.dart';
import '../widgets/section_card.dart';

/// Daftar karyawan yang sudah resign / dinonaktifkan.
///
/// Karyawan resign tidak dihapus: datanya tetap ada di server, hanya akunnya
/// dinonaktifkan sehingga tidak muncul di daftar karyawan aktif. Halaman ini
/// bisa mengaktifkan kembali bila resign dibatalkan.
class ResignedKaryawanScreen extends StatefulWidget {
  const ResignedKaryawanScreen({super.key});

  @override
  State<ResignedKaryawanScreen> createState() => _ResignedKaryawanScreenState();
}

class _ResignedKaryawanScreenState extends State<ResignedKaryawanScreen> {
  final TextEditingController _searchController = TextEditingController();
  bool _isLoading = true;
  String? _error;
  List<KaryawanItem> _karyawan = const <KaryawanItem>[];
  String _query = '';
  int? _processingId;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetch() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final List<KaryawanItem> hasil = await KaryawanService.fetchAll();
      if (!mounted) return;
      setState(() {
        _karyawan = hasil
            .where((KaryawanItem item) => !item.statusAktif)
            .toList();
        _isLoading = false;
      });
    } on KaryawanServiceException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Gagal terhubung ke server';
        _isLoading = false;
      });
    }
  }

  List<KaryawanItem> get _filtered {
    final String keyword = _query.trim().toLowerCase();
    if (keyword.isEmpty) return _karyawan;
    return _karyawan.where((KaryawanItem item) {
      return item.namaLengkap.toLowerCase().contains(keyword) ||
          item.username.toLowerCase().contains(keyword) ||
          item.nik.toLowerCase().contains(keyword) ||
          item.departemen.toLowerCase().contains(keyword);
    }).toList();
  }

  String _initials(String name) {
    final List<String> parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((String p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) + parts.last.substring(0, 1))
        .toUpperCase();
  }

  Future<void> _aktifkanKembali(KaryawanItem item) async {
    final String nama =
        item.namaLengkap.isEmpty ? item.username : item.namaLengkap;
    final bool? yakin = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Aktifkan Kembali?'),
        content: Text(
          '$nama akan diaktifkan kembali dan bisa login seperti biasa.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Aktifkan'),
          ),
        ],
      ),
    );
    if (yakin != true || !mounted) return;

    setState(() => _processingId = item.id);
    try {
      await EmployeeService.update(
        id: item.id,
        employeeId: item.id,
        userId: item.userId > 0 ? item.userId : item.id,
        namaLengkap: item.namaLengkap,
        username: item.username,
        email: item.email,
        mobileNo: item.mobileNo,
        statusAktif: true,
      );
      if (!mounted) return;
      AppToast.success('Karyawan berhasil diaktifkan kembali');
      await _fetch();
    } on EmployeeServiceException catch (e) {
      if (mounted) AppToast.error(e.message);
    } catch (_) {
      if (mounted) AppToast.error('Terjadi kesalahan koneksi ke server');
    } finally {
      if (mounted) setState(() => _processingId = null);
    }
  }

  Widget _buildCard(KaryawanItem item) {
    final String nama =
        item.namaLengkap.isEmpty ? item.username : item.namaLengkap;
    final bool diproses = _processingId == item.id;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SectionCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                CircleAvatar(
                  radius: 21,
                  backgroundColor: AppColors.primary.withValues(alpha: 0.10),
                  child: Text(
                    _initials(nama),
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        nama,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        <String>[
                          if (item.username.isNotEmpty) '@${item.username}',
                          if (item.departemen.isNotEmpty) item.departemen,
                        ].join(' • '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.danger.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: const Text(
                    'Resign',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.danger,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: diproses ? null : () => _aktifkanKembali(item),
                icon: diproses
                    ? const SizedBox(
                        width: 15,
                        height: 15,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.person_add_alt_1_rounded, size: 17),
                label: Text(diproses ? 'Memproses...' : 'Aktifkan Kembali'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.danger),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _fetch,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Coba lagi'),
              ),
            ],
          ),
        ),
      );
    }
    final List<KaryawanItem> tampil = _filtered;
    if (tampil.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: SectionCard(
          child: AnimatedEmptyState(
            message: 'Belum ada karyawan resign',
            description: 'Karyawan yang di-resign akan muncul di sini.',
            emoji: '🎉',
          ),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
      itemCount: tampil.length,
      itemBuilder: (_, int index) => _buildCard(tampil[index]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const GlassAppBar(title: Text('Karyawan Resign')),
      body: SafeArea(
        top: false,
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              child: TextField(
                controller: _searchController,
                onChanged: (String value) => setState(() => _query = value),
                decoration: InputDecoration(
                  hintText: 'Cari nama, username, NIK, atau departemen',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _query = '');
                          },
                          icon: const Icon(Icons.close_rounded),
                        ),
                  filled: true,
                  fillColor: AppColors.field,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                ),
              ),
            ),
            Expanded(child: _buildBody()),
          ],
        ),
      ),
    );
  }
}
