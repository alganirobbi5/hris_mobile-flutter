import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import '../services/app_session.dart';
import '../services/karyawan_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_toast.dart';
import '../widgets/glass_app_bar.dart';
import '../widgets/section_card.dart';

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
    return tampil.isNotEmpty && tampil.every((KaryawanItem item) => _selected.contains(item.id));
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

  Future<void> _hapus() async {
    if (_selected.isEmpty) return;
    final bool? konfirmasi = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('Hapus karyawan terpilih?'),
        content: Text(
          'Yakin ingin menghapus ${_selected.length} karyawan terpilih? '
          'Data akun karyawan yang dihapus tidak dapat dikembalikan.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (konfirmasi != true) return;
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
            }),
          )
          .timeout(const Duration(seconds: 30));
      if (!mounted) return;
      if (response.statusCode == 200 || response.statusCode == 201) {
        AppToast.success('Karyawan berhasil dihapus');
        await _fetch();
      } else {
        AppToast.error('Gagal menghapus karyawan');
      }
    } catch (_) {
      if (mounted) AppToast.error('Gagal terhubung ke server');
    } finally {
      if (mounted) setState(() => _isDeleting = false);
    }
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
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      onChanged: (String value) => setState(() => _query = value),
                      decoration: const InputDecoration(
                        hintText: 'Cari nama, username, atau NIK...',
                        prefixIcon: Icon(Icons.search_rounded),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: _toggleSelectAll,
                    child: Text(_semuaTerpilih ? 'Batal Pilih' : 'Select All'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                      ? Center(child: Text(_error!))
                      : RefreshIndicator(
                          onRefresh: _fetch,
                          child: ListView.builder(
                            padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
                            itemCount: tampil.length,
                            itemBuilder: (BuildContext context, int index) {
                              final KaryawanItem item = tampil[index];
                              final bool selected = _selected.contains(item.id);
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: SectionCard(
                                  child: ListTile(
                                    onTap: () {
                                      setState(() {
                                        if (selected) {
                                          _selected.remove(item.id);
                                        } else {
                                          _selected.add(item.id);
                                        }
                                      });
                                    },
                                    leading: Checkbox(
                                      value: selected,
                                      onChanged: (bool? v) {
                                        setState(() {
                                          if (v == true) {
                                            _selected.add(item.id);
                                          } else {
                                            _selected.remove(item.id);
                                          }
                                        });
                                      },
                                    ),
                                    title: Text(
                                      item.namaLengkap.isEmpty ? 'Tanpa Nama' : item.namaLengkap,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                    subtitle: Text(
                                      '@${item.username}${item.divisi.isNotEmpty || item.departemen.isNotEmpty ? ' • ${item.divisi} ${item.departemen}'.trim() : ''}',
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
            ),
            if (_selected.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
                    onPressed: _isDeleting ? null : _hapus,
                    child: Text(
                      'Hapus Karyawan Terpilih (${_selected.length})',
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