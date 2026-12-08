import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import '../services/app_session.dart';
import '../services/karyawan_service.dart';
import '../theme/app_theme.dart';
import '../widgets/animated_empty_state.dart';
import '../widgets/app_toast.dart';
import '../widgets/glass_app_bar.dart';

class HapusKaryawanScreen extends StatefulWidget {
  const HapusKaryawanScreen({super.key});

  @override
  State<HapusKaryawanScreen> createState() => _HapusKaryawanScreenState();
}

class _HapusKaryawanScreenState extends State<HapusKaryawanScreen> {
  bool _isLoading = true;
  String? _error;
  List<KaryawanItem> _karyawan = const <KaryawanItem>[];
  final Set<int> _selected = <int>{};
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  bool _isDeleting = false;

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
        _karyawan = hasil;
        _isLoading = false;
        _selected.clear();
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
          item.nik.toLowerCase().contains(keyword);
    }).toList();
  }

  bool get _semuaTerpilih {
    final List<KaryawanItem> tampil = _filtered;
    return tampil.isNotEmpty &&
        tampil.every((KaryawanItem item) => _selected.contains(item.id));
  }

  void _toggleSelectAll() {
    setState(() {
      final List<KaryawanItem> tampil = _filtered;
      if (_semuaTerpilih) {
        for (final KaryawanItem item in tampil) {
          _selected.remove(item.id);
        }
      } else {
        for (final KaryawanItem item in tampil) {
          _selected.add(item.id);
        }
      }
    });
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

  Future<String?> _mintaAlasan() async {
    final List<String> names = _karyawan
        .where((KaryawanItem item) => _selected.contains(item.id))
        .map((KaryawanItem item) =>
            item.namaLengkap.isEmpty ? item.username : item.namaLengkap)
        .toList();
    final String ringkas = names.take(3).join(', ');
    final String sisa =
        names.length > 3 ? ' dan ${names.length - 3} lainnya' : '';

    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (BuildContext sheetContext) {
        final TextEditingController reasonController = TextEditingController();
        String? errorText;
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setSheetState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 10,
                bottom: MediaQuery.of(context).viewInsets.bottom + 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Center(
                    child: Container(
                      width: 44,
                      height: 4.5,
                      decoration: BoxDecoration(
                        color: AppColors.border,
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: <Widget>[
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: AppColors.danger.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(
                          Icons.person_remove_rounded,
                          color: AppColors.danger,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'Hapus ${_selected.length} Karyawan?',
                              style: const TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '$ringkas$sisa',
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
                    ],
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: reasonController,
                    maxLines: 3,
                    onChanged: (_) {
                      if (errorText != null) {
                        setSheetState(() => errorText = null);
                      }
                    },
                    decoration: InputDecoration(
                      labelText: 'Alasan Penghapusan',
                      hintText: 'Contoh: karyawan mengundurkan diri',
                      alignLabelWithHint: true,
                      errorText: errorText,
                      prefixIcon: const Padding(
                        padding: EdgeInsets.only(bottom: 52),
                        child: Icon(Icons.notes_rounded),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.warning.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppColors.warning.withValues(alpha: 0.25),
                      ),
                    ),
                    child: const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Icon(
                          Icons.info_outline_rounded,
                          size: 17,
                          color: AppColors.warning,
                        ),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Akun tidak dapat login lagi. Pengguna yang masih login akan melihat pesan "Akun tersebut telah dihapus oleh Admin".',
                            style: TextStyle(
                              fontSize: 11.5,
                              height: 1.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _isDeleting
                              ? null
                              : () => Navigator.pop(sheetContext),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(50),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: const Text('Batal'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: FilledButton.icon(
                          onPressed: _isDeleting
                              ? null
                              : () {
                                  final String reason =
                                      reasonController.text.trim();
                                  if (reason.isEmpty) {
                                    setSheetState(
                                      () => errorText =
                                          'Alasan penghapusan wajib diisi',
                                    );
                                    return;
                                  }
                                  Navigator.pop(sheetContext, reason);
                                },
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.danger,
                            minimumSize: const Size.fromHeight(50),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          icon: const Icon(Icons.delete_outline_rounded, size: 19),
                          label: const Text('Hapus Karyawan'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _hapus() async {
    if (_selected.isEmpty || _isDeleting) return;
    final String? reason = await _mintaAlasan();
    if (reason == null || reason.trim().isEmpty) return;
    setState(() => _isDeleting = true);
    try {
      final String? token = await AppSession.resolveToken();
      final http.Response response = await http
          .post(
            ApiConfig.uri('employees.php'),
            headers: ApiConfig.authHeaders(token),
            body: jsonEncode(<String, dynamic>{
              'action': 'bulk_delete',
              'employee_ids': _selected.toList(),
              'reason': reason.trim(),
            }),
          )
          .timeout(const Duration(seconds: 30));
      if (!mounted) return;
      final String pesan = _pesanRespons(response, 'Karyawan berhasil dihapus');
      if (response.statusCode == 200 || response.statusCode == 201) {
        AppToast.success(pesan);
        await _fetch();
      } else {
        AppToast.error(pesan);
      }
    } catch (_) {
      if (mounted) AppToast.error('Gagal terhubung ke server');
    } finally {
      if (mounted) setState(() => _isDeleting = false);
    }
  }

  String _pesanRespons(http.Response response, String fallback) {
    try {
      final dynamic decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        final String message =
            (decoded['message'] ?? decoded['error'] ?? '').toString().trim();
        if (message.isNotEmpty && message.toLowerCase() != 'null') {
          return message;
        }
      }
    } catch (_) {}
    return fallback;
  }

  @override
  Widget build(BuildContext context) {
    final List<KaryawanItem> tampil = _filtered;
    return Scaffold(
      appBar: const GlassAppBar(title: Text('Hapus Karyawan')),
      body: SafeArea(
        top: false,
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
              child: _buildHeader(),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      onChanged: (String value) =>
                          setState(() => _query = value),
                      decoration: InputDecoration(
                        hintText: 'Cari nama, username, atau NIK...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: _query.isEmpty
                            ? null
                            : IconButton(
                                tooltip: 'Bersihkan pencarian',
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() => _query = '');
                                },
                                icon: const Icon(Icons.close_rounded),
                              ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _SelectAllChip(
                    active: _semuaTerpilih,
                    enabled: tampil.isNotEmpty,
                    onTap: _toggleSelectAll,
                  ),
                ],
              ),
            ),
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Text(
                                _error!,
                                style: const TextStyle(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 8),
                              TextButton.icon(
                                onPressed: _fetch,
                                icon: const Icon(Icons.refresh_rounded),
                                label: const Text('Muat Ulang'),
                              ),
                            ],
                          ),
                        )
                      : RefreshIndicator(
                          onRefresh: _fetch,
                          color: AppColors.primary,
                          child: tampil.isEmpty
                              ? ListView(
                                  physics:
                                      const AlwaysScrollableScrollPhysics(),
                                  children: <Widget>[
                                    const SizedBox(height: 32),
                                    AnimatedEmptyState(
                                      message: _query.isEmpty
                                          ? 'Belum ada karyawan.'
                                          : 'Karyawan tidak ditemukan.',
                                      description: _query.isEmpty
                                          ? 'Data karyawan akan muncul di sini.'
                                          : 'Coba kata kunci lain.',
                                      emoji: '🔎',
                                    ),
                                  ],
                                )
                              : ListView.builder(
                                  physics:
                                      const AlwaysScrollableScrollPhysics(),
                                  padding: const EdgeInsets.fromLTRB(
                                    20,
                                    8,
                                    20,
                                    140,
                                  ),
                                  itemCount: tampil.length,
                                  itemBuilder:
                                      (BuildContext context, int index) {
                                    final KaryawanItem item = tampil[index];
                                    final bool selected =
                                        _selected.contains(item.id);
                                    return Padding(
                                      padding:
                                          const EdgeInsets.only(bottom: 10),
                                      child: _KaryawanDeleteCard(
                                        item: item,
                                        selected: selected,
                                        initials: _initials(item.namaLengkap),
                                        onTap: () {
                                          setState(() {
                                            if (selected) {
                                              _selected.remove(item.id);
                                            } else {
                                              _selected.add(item.id);
                                            }
                                          });
                                        },
                                      ),
                                    );
                                  },
                                ),
                        ),
            ),
          ],
        ),
      ),
      bottomSheet: _selected.isEmpty
          ? null
          : Container(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              decoration: BoxDecoration(
                color: AppColors.surface,
                border: const Border(
                  top: BorderSide(color: AppColors.border),
                ),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 18,
                    offset: const Offset(0, -6),
                  ),
                ],
              ),
              child: SafeArea(
                top: false,
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(
                            '${_selected.length} karyawan dipilih',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            'Penghapusan membutuhkan alasan.',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    FilledButton.icon(
                      onPressed: _isDeleting ? null : _hapus,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.danger,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: _isDeleting
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.delete_outline_rounded, size: 18),
                      label: Text(_isDeleting ? 'Menghapus...' : 'Hapus'),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: AppColors.danger.withValues(alpha: 0.18),
        ),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x0A0F172A),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.danger.withValues(alpha: 0.09),
              borderRadius: BorderRadius.circular(15),
            ),
            child: const Icon(
              Icons.person_remove_rounded,
              color: AppColors.danger,
              size: 24,
            ),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Kelola Penghapusan Akun',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                SizedBox(height: 3),
                Text(
                  'Pilih karyawan yang akan dihapus. Alasan penghapusan wajib diisi.',
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.4,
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
}

class _SelectAllChip extends StatelessWidget {
  const _SelectAllChip({
    required this.active,
    required this.enabled,
    required this.onTap,
  });

  final bool active;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          decoration: BoxDecoration(
            color: active
                ? AppColors.primary.withValues(alpha: 0.1)
                : AppColors.field,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: active
                  ? AppColors.primary.withValues(alpha: 0.35)
                  : Colors.transparent,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                active
                    ? Icons.check_circle_rounded
                    : Icons.checklist_rounded,
                size: 17,
                color: active ? AppColors.primary : AppColors.textSecondary,
              ),
              const SizedBox(width: 5),
              Text(
                active ? 'Batal' : 'Semua',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color:
                      active ? AppColors.primary : AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _KaryawanDeleteCard extends StatelessWidget {
  const _KaryawanDeleteCard({
    required this.item,
    required this.selected,
    required this.initials,
    required this.onTap,
  });

  final KaryawanItem item;
  final bool selected;
  final String initials;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final List<String> chips = <String>[
      if (item.divisi.isNotEmpty) item.divisi,
      if (item.departemen.isNotEmpty) item.departemen,
    ];
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        color: selected
            ? AppColors.danger.withValues(alpha: 0.045)
            : AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: selected
              ? AppColors.danger.withValues(alpha: 0.4)
              : AppColors.border,
        ),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x080F172A),
            blurRadius: 12,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: <Widget>[
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: selected ? AppColors.danger : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: selected ? AppColors.danger : AppColors.border,
                      width: 1.6,
                    ),
                  ),
                  child: selected
                      ? const Icon(
                          Icons.check_rounded,
                          size: 16,
                          color: Colors.white,
                        )
                      : null,
                ),
                const SizedBox(width: 12),
                Container(
                  width: 42,
                  height: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    initials,
                    style: const TextStyle(
                      fontSize: 13,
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
                        item.namaLengkap.isEmpty
                            ? 'Tanpa Nama'
                            : item.namaLengkap,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item.username.isEmpty
                            ? 'Tanpa username'
                            : '@${item.username}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      if (chips.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: <Widget>[
                            for (final String chip in chips)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.field,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  chip,
                                  style: const TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Icon(
                  selected
                      ? Icons.remove_circle_rounded
                      : Icons.chevron_right_rounded,
                  color:
                      selected ? AppColors.danger : AppColors.textSecondary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
