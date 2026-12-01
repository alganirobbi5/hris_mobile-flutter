import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import '../services/app_session.dart';
import '../theme/app_theme.dart';
import '../widgets/app_toast.dart';
import '../widgets/glass_app_bar.dart';

class _OrgItem {
  const _OrgItem({required this.id, required this.name, this.description = ''});

  final int id;
  final String name;
  final String description;

  factory _OrgItem.fromJson(Map<String, dynamic> json) {
    int? toInt(dynamic v) {
      if (v is int) return v;
      return int.tryParse(v?.toString().trim() ?? '');
    }

    String toText(dynamic v) {
      if (v == null) return '';
      final String t = v.toString().trim();
      return t.toLowerCase() == 'null' ? '' : t;
    }

    final int id = toInt(json['id'] ?? json['division_id'] ?? json['department_id']) ?? 0;
    final String name = toText(json['name'] ?? json['nama'] ?? json['divisi'] ?? json['departemen'] ?? json['division'] ?? json['department']);
    final String description = toText(json['description'] ?? json['deskripsi'] ?? json['keterangan']);
    return _OrgItem(id: id, name: name, description: description);
  }
}

class KelolaDivisiDepartemenScreen extends StatefulWidget {
  const KelolaDivisiDepartemenScreen({super.key});

  @override
  State<KelolaDivisiDepartemenScreen> createState() =>
      _KelolaDivisiDepartemenScreenState();
}

class _KelolaDivisiDepartemenScreenState
    extends State<KelolaDivisiDepartemenScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  List<_OrgItem> _divisi = const <_OrgItem>[];
  List<_OrgItem> _departemen = const <_OrgItem>[];
  bool _isLoading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) setState(() {});
    });
    _fetchAll();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  bool get _isDivisiTab => _tabController.index == 0;
  String get _endpoint => _isDivisiTab ? 'divisions.php' : 'departments.php';
  String get _label => _isDivisiTab ? 'Divisi' : 'Departemen';
  List<_OrgItem> get _activeList => _isDivisiTab ? _divisi : _departemen;

  Future<void> _fetchAll() async {
    await Future.wait(<Future<void>>[_fetchDivisi(), _fetchDepartemen()]);
  }

  Future<void> _fetchDivisi() async {
    final List<_OrgItem> items = await _fetchItems('divisions.php');
    if (!mounted) return;
    setState(() => _divisi = items);
  }

  Future<void> _fetchDepartemen() async {
    final List<_OrgItem> items = await _fetchItems('departments.php');
    if (!mounted) return;
    setState(() => _departemen = items);
  }

  Future<List<_OrgItem>> _fetchItems(String endpoint) async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }
    try {
      final String? token = await AppSession.resolveToken();
      final http.Response response = await http
          .get(ApiConfig.uri(endpoint), headers: ApiConfig.authHeaders(token))
          .timeout(const Duration(seconds: 20));
      if (response.statusCode != 200) {
        if (mounted) setState(() => _error = 'Gagal memuat data $_label.');
        return endpoint == 'divisions.php' ? _divisi : _departemen;
      }
      final dynamic decoded = jsonDecode(response.body);
      dynamic raw = decoded;
      if (decoded is Map<String, dynamic>) {
        raw = decoded['data'] ??
            decoded['divisions'] ??
            decoded['departments'] ??
            decoded['result'] ??
            decoded['items'];
      }
      final List<_OrgItem> items = <_OrgItem>[];
      if (raw is List) {
        for (final dynamic item in raw) {
          if (item is Map) {
            final _OrgItem parsed =
                _OrgItem.fromJson(Map<String, dynamic>.from(item));
            if (parsed.name.isNotEmpty) items.add(parsed);
          } else if (item != null) {
            final String name = item.toString().trim();
            if (name.isNotEmpty) {
              items.add(_OrgItem(id: 0, name: name));
            }
          }
        }
      }
      if (mounted) setState(() => _isLoading = false);
      return items;
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _error = 'Gagal terhubung ke server.';
        });
      }
      return endpoint == 'divisions.php' ? _divisi : _departemen;
    }
  }

  Future<void> _refreshActive() async {
    if (_isDivisiTab) {
      await _fetchDivisi();
    } else {
      await _fetchDepartemen();
    }
  }

  InputDecoration _fieldDecoration(String label) {
    return InputDecoration(
      labelText: label,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.4),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      isDense: true,
    );
  }

  Future<void> _showForm({_OrgItem? item}) async {
    final bool isEdit = item != null;
    final bool isDivisi = _isDivisiTab;
    final TextEditingController nameController =
        TextEditingController(text: item?.name ?? '');
    final TextEditingController descController =
        TextEditingController(text: item?.description ?? '');

    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        title: Text(
          isEdit ? 'Edit ${isDivisi ? 'Divisi' : 'Departemen'}' : 'Tambah ${isDivisi ? 'Divisi' : 'Departemen'}',
        ),
        content: SizedBox(
          width: MediaQuery.of(context).size.width,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                TextField(
                  controller: nameController,
                  decoration: _fieldDecoration('Nama ${isDivisi ? 'Divisi' : 'Departemen'}'),
                ),
                if (isDivisi) ...<Widget>[
                  const SizedBox(height: 14),
                  TextField(
                    controller: descController,
                    maxLines: 3,
                    decoration: _fieldDecoration('Deskripsi'),
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final String name = nameController.text.trim();
    final String desc = descController.text.trim();
    if (name.isEmpty) {
      AppToast.error('Nama ${isDivisi ? 'divisi' : 'departemen'} wajib diisi.');
      return;
    }
    try {
      final String? token = await AppSession.resolveToken();
      final Map<String, dynamic> body = <String, dynamic>{
        'action': isEdit ? 'update' : 'add',
        'name': name,
        'nama': name,
      };
      if (isEdit && item.id > 0) body['id'] = item.id;
      if (isDivisi) {
        body['description'] = desc;
        body['deskripsi'] = desc;
        body['divisi'] = name;
      } else {
        body['departemen'] = name;
        body['department'] = name;
      }
      final http.Response response = await http
          .post(
            ApiConfig.uri(_endpoint),
            headers: ApiConfig.authHeaders(token),
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 20));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        AppToast.error('Gagal menyimpan ${isDivisi ? 'divisi' : 'departemen'}.');
        return;
      }
      AppToast.success(
        isEdit
            ? '${isDivisi ? 'Divisi' : 'Departemen'} berhasil diperbarui.'
            : '${isDivisi ? 'Divisi' : 'Departemen'} berhasil ditambahkan.',
      );
      await _refreshActive();
    } catch (_) {
      AppToast.error('Gagal terhubung ke server.');
    }
  }

  Future<void> _hapus(_OrgItem item) async {
    final bool isDivisi = _isDivisiTab;
    final bool? yakin = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text('Hapus ${isDivisi ? 'Divisi' : 'Departemen'}?'),
        content: Text(
          '"${item.name}" akan dihapus. Tindakan ini tidak dapat dibatalkan.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (yakin != true) return;
    try {
      final String? token = await AppSession.resolveToken();
      final http.Response response = await http
          .post(
            ApiConfig.uri(_endpoint),
            headers: ApiConfig.authHeaders(token),
            body: jsonEncode(<String, dynamic>{
              'action': 'delete',
              'id': item.id,
              'name': item.name,
              'nama': item.name,
            }),
          )
          .timeout(const Duration(seconds: 20));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        AppToast.error('Gagal menghapus ${isDivisi ? 'divisi' : 'departemen'}.');
        return;
      }
      AppToast.success('${isDivisi ? 'Divisi' : 'Departemen'} berhasil dihapus.');
      await _refreshActive();
    } catch (_) {
      AppToast.error('Gagal terhubung ke server.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final List<_OrgItem> items = _activeList;
    return Scaffold(
      appBar: const GlassAppBar(title: Text('Kelola Divisi & Departemen')),
      body: SafeArea(
        top: false,
        child: Column(
          children: <Widget>[
            TabBar(
              controller: _tabController,
              tabs: const <Tab>[
                Tab(text: 'Divisi'),
                Tab(text: 'Departemen'),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      _isDivisiTab ? 'Daftar Divisi' : 'Daftar Departemen',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: () => _showForm(),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: Text('Tambah ${_isDivisiTab ? 'Divisi' : 'Departemen'}'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _isLoading && items.isEmpty
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null && items.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Text(_error!),
                              const SizedBox(height: 8),
                              TextButton(
                                onPressed: _refreshActive,
                                child: const Text('Muat Ulang'),
                              ),
                            ],
                          ),
                        )
                      : RefreshIndicator(
                          onRefresh: _refreshActive,
                          child: items.isEmpty
                              ? ListView(
                                  children: <Widget>[
                                    const SizedBox(height: 80),
                                    Center(
                                      child: Text(
                                        'Belum ada ${_isDivisiTab ? 'divisi' : 'departemen'}.',
                                        style: const TextStyle(
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ),
                                  ],
                                )
                              : ListView.separated(
                                  itemCount: items.length,
                                  separatorBuilder: (_, _) =>
                                      const Divider(height: 1),
                                  itemBuilder: (BuildContext context, int index) {
                                    final _OrgItem item = items[index];
                                    return ListTile(
                                      title: Text(item.name),
                                      subtitle: _isDivisiTab &&
                                              item.description.isNotEmpty
                                          ? Text(item.description)
                                          : null,
                                      trailing: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: <Widget>[
                                          IconButton(
                                            tooltip: 'Edit',
                                            icon: const Icon(
                                              Icons.edit_outlined,
                                              color: AppColors.primary,
                                            ),
                                            onPressed: () => _showForm(item: item),
                                          ),
                                          IconButton(
                                            tooltip: 'Hapus',
                                            icon: const Icon(
                                              Icons.delete_outline,
                                              color: AppColors.danger,
                                            ),
                                            onPressed: () => _hapus(item),
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                        ),
            ),
          ],
        ),
      ),
    );
  }
}