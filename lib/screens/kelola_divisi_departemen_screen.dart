import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import '../services/app_session.dart';
import '../theme/app_theme.dart';
import '../widgets/app_toast.dart';
import '../widgets/glass_app_bar.dart';

class _OrgItem {
  const _OrgItem({
    required this.id,
    required this.name,
    this.description = '',
    this.divisionId,
    this.divisionName = '',
  });

  final int id;
  final String name;
  final String description;
  final int? divisionId;
  final String divisionName;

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

    final int id =
        toInt(json['id'] ?? json['department_id'] ?? json['division_id']) ?? 0;
    final String name = toText(json['name'] ??
        json['nama'] ??
        json['departemen'] ??
        json['department'] ??
        json['divisi'] ??
        json['division']);
    final String description =
        toText(json['description'] ?? json['deskripsi'] ?? json['keterangan']);
    final int? divisionId = toInt(
      json['division_id'] ?? json['divisi_id'] ?? json['parent_division_id'],
    );
    final String divisionName = toText(json['division_name'] ??
        json['nama_divisi'] ??
        json['divisi_name'] ??
        json['division']);
    return _OrgItem(
      id: id,
      name: name,
      description: description,
      divisionId: divisionId,
      divisionName: divisionName,
    );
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
  List<_OrgItem> get _activeList => _isDivisiTab ? _divisi : _departemen;

  Future<void> _fetchAll() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final String? token = await AppSession.resolveToken();
      final List<List<_OrgItem>> results = await Future.wait(<Future<List<_OrgItem>>>[
        _fetchItems('divisions.php', token),
        _fetchItems('departments.php', token),
      ]);
      if (!mounted) return;
      setState(() {
        _divisi = results[0];
        _departemen = results[1];
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = 'Gagal terhubung ke server.';
      });
    }
  }

  Future<List<_OrgItem>> _fetchItems(String endpoint, String? token) async {
    try {
      final http.Response response = await http
          .get(ApiConfig.uri(endpoint), headers: ApiConfig.authHeaders(token))
          .timeout(const Duration(seconds: 20));
      if (response.statusCode != 200) return const <_OrgItem>[];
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
            if (name.isNotEmpty) items.add(_OrgItem(id: 0, name: name));
          }
        }
      }
      return items;
    } catch (_) {
      return const <_OrgItem>[];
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

  String _pesanDariRespons(http.Response response, String fallback) {
    try {
      final dynamic decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        final String msg =
            (decoded['message'] ?? decoded['error'] ?? decoded['pesan'] ?? '')
                .toString()
                .trim();
        if (msg.isNotEmpty && msg.toLowerCase() != 'null') return msg;
      }
    } catch (_) {}
    return fallback;
  }

  bool _responsSukses(http.Response response) {
    if (response.statusCode < 200 || response.statusCode >= 300) return false;
    try {
      final dynamic decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        if (decoded['success'] == true) return true;
        if (decoded['success'] == false) return false;
        final String status =
            (decoded['status'] ?? '').toString().trim().toLowerCase();
        if (status == 'ok' || status == 'success' || status == 'true') {
          return true;
        }
        if (status == 'error' || status == 'failed' || status == 'false') {
          return false;
        }
      }
    } catch (_) {}
    return true;
  }

  String _divisionNameById(int? id) {
    if (id == null || id <= 0) return '';
    for (final _OrgItem d in _divisi) {
      if (d.id == id) return d.name;
    }
    return '';
  }

  Future<void> _showForm({_OrgItem? item}) async {
    final bool isEdit = item != null;
    final bool isDivisi = _isDivisiTab;
    final TextEditingController nameController =
        TextEditingController(text: item?.name ?? '');
    final TextEditingController descController =
        TextEditingController(text: item?.description ?? '');
    int? selectedDivisionId = item?.divisionId;

    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => StatefulBuilder(
        builder: (BuildContext context, StateSetter setDialogState) {
          return AlertDialog(
            insetPadding:
                const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            title: Text(
              isEdit
                  ? 'Edit ${isDivisi ? 'Divisi' : 'Departemen'}'
                  : 'Tambah ${isDivisi ? 'Divisi' : 'Departemen'}',
            ),
            content: SizedBox(
              width: MediaQuery.of(context).size.width,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    TextField(
                      controller: nameController,
                      decoration: _fieldDecoration(
                          'Nama ${isDivisi ? 'Divisi' : 'Departemen'}'),
                    ),
                    if (isDivisi) ...<Widget>[
                      const SizedBox(height: 14),
                      TextField(
                        controller: descController,
                        maxLines: 3,
                        decoration: _fieldDecoration('Deskripsi'),
                      ),
                    ],
                    if (!isDivisi) ...<Widget>[
                      const SizedBox(height: 14),
                      DropdownButtonFormField<int?>(
                        initialValue: selectedDivisionId,
                        isExpanded: true,
                        decoration: _fieldDecoration('Divisi Induk'),
                        items: <DropdownMenuItem<int?>>[
                          const DropdownMenuItem<int?>(
                            value: null,
                            child: Text('Tanpa Divisi'),
                          ),
                          ..._divisi.map(
                            (_OrgItem d) => DropdownMenuItem<int?>(
                              value: d.id,
                              child: Text(d.name),
                            ),
                          ),
                        ],
                        onChanged: (int? v) =>
                            setDialogState(() => selectedDivisionId = v),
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
          );
        },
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
        'action': isEdit ? 'update' : 'create',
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
        final int? divId = selectedDivisionId;
        if (divId != null && divId > 0) {
          body['division_id'] = divId;
          body['divisi_id'] = divId;
        } else {
          body['division_id'] = 0;
          body['divisi_id'] = 0;
        }
      }
      final http.Response response = await http
          .post(
            ApiConfig.uri(_endpoint),
            headers: ApiConfig.authHeaders(token),
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 20));
      if (!_responsSukses(response)) {
        AppToast.error(_pesanDariRespons(
          response,
          'Gagal menyimpan ${isDivisi ? 'divisi' : 'departemen'}.',
        ));
        return;
      }
      AppToast.success(
        isEdit
            ? '${isDivisi ? 'Divisi' : 'Departemen'} berhasil diperbarui.'
            : '${isDivisi ? 'Divisi' : 'Departemen'} berhasil ditambahkan.',
      );
      await _fetchAll();
    } catch (_) {
      AppToast.error('Gagal terhubung ke server.');
    }
  }

  Future<void> _aturDepartemen(_OrgItem divisi) async {
    final Set<int> selected = _departemen
        .where((_OrgItem d) => d.divisionId == divisi.id)
        .map((_OrgItem d) => d.id)
        .toSet();
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => StatefulBuilder(
        builder: (BuildContext context, StateSetter setDialogState) {
          return AlertDialog(
            insetPadding:
                const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            title: Text('Atur Departemen - ${divisi.name}'),
            content: SizedBox(
              width: MediaQuery.of(context).size.width,
              child: _departemen.isEmpty
                  ? const Text('Belum ada departemen.')
                  : SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: _departemen.map((_OrgItem dep) {
                          final bool checked = selected.contains(dep.id);
                          final String induk = dep.divisionId == divisi.id
                              ? divisi.name
                              : _divisionNameById(dep.divisionId);
                          return CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            value: checked,
                            title: Text(dep.name),
                            subtitle: induk.isNotEmpty
                                ? Text('Divisi: $induk')
                                : const Text('Tanpa Divisi'),
                            onChanged: (bool? v) {
                              setDialogState(() {
                                if (v == true) {
                                  selected.add(dep.id);
                                } else {
                                  selected.remove(dep.id);
                                }
                              });
                            },
                          );
                        }).toList(),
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
          );
        },
      ),
    );
    if (ok != true) return;
    try {
      final String? token = await AppSession.resolveToken();
      final http.Response response = await http
          .post(
            ApiConfig.uri('departments.php'),
            headers: ApiConfig.authHeaders(token),
            body: jsonEncode(<String, dynamic>{
              'action': 'assign_division',
              'division_id': divisi.id,
              'divisi_id': divisi.id,
              'department_ids': selected.toList(),
              'departemen_ids': selected.toList(),
            }),
          )
          .timeout(const Duration(seconds: 20));
      if (!_responsSukses(response)) {
        AppToast.error(_pesanDariRespons(response, 'Gagal mengatur departemen.'));
        return;
      }
      AppToast.success('Departemen divisi berhasil diperbarui.');
      await _fetchAll();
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
      if (!_responsSukses(response)) {
        AppToast.error(_pesanDariRespons(
          response,
          'Gagal menghapus ${isDivisi ? 'divisi' : 'departemen'}.',
        ));
        return;
      }
      AppToast.success('${isDivisi ? 'Divisi' : 'Departemen'} berhasil dihapus.');
      await _fetchAll();
    } catch (_) {
      AppToast.error('Gagal terhubung ke server.');
    }
  }

  Widget _buildDivisiTile(_OrgItem item) {
    final List<_OrgItem> members =
        _departemen.where((_OrgItem d) => d.divisionId == item.id).toList();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      item.name,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Edit',
                    icon: const Icon(Icons.edit_outlined, color: AppColors.primary),
                    onPressed: () => _showForm(item: item),
                  ),
                  IconButton(
                    tooltip: 'Hapus',
                    icon: const Icon(Icons.delete_outline, color: AppColors.danger),
                    onPressed: () => _hapus(item),
                  ),
                ],
              ),
              if (item.description.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    item.description,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              const Text(
                'Departemen anggota:',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              if (members.isEmpty)
                const Text(
                  'Belum ada departemen di divisi ini.',
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                )
              else
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: members
                      .map(
                        (_OrgItem d) => Chip(
                          label: Text(d.name),
                          visualDensity: VisualDensity.compact,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                        ),
                      )
                      .toList(),
                ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => _aturDepartemen(item),
                icon: const Icon(Icons.playlist_add_check_rounded, size: 18),
                label: const Text('Atur Departemen'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDepartemenTile(_OrgItem item) {
    final String divisiName =
        item.divisionName.isNotEmpty ? item.divisionName : _divisionNameById(item.divisionId);
    return ListTile(
      title: Text(item.name),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Wrap(
          spacing: 6,
          runSpacing: 4,
          children: <Widget>[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                divisiName.isNotEmpty ? 'Divisi: $divisiName' : 'Tanpa Divisi',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primary,
                ),
              ),
            ),
          ],
        ),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          IconButton(
            tooltip: 'Edit',
            icon: const Icon(Icons.edit_outlined, color: AppColors.primary),
            onPressed: () => _showForm(item: item),
          ),
          IconButton(
            tooltip: 'Hapus',
            icon: const Icon(Icons.delete_outline, color: AppColors.danger),
            onPressed: () => _hapus(item),
          ),
        ],
      ),
    );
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
                                onPressed: _fetchAll,
                                child: const Text('Muat Ulang'),
                              ),
                            ],
                          ),
                        )
                      : RefreshIndicator(
                          onRefresh: _fetchAll,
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
                                      _isDivisiTab ? const SizedBox.shrink() : const Divider(height: 1),
                                  itemBuilder: (BuildContext context, int index) {
                                    final _OrgItem item = items[index];
                                    return _isDivisiTab
                                        ? _buildDivisiTile(item)
                                        : _buildDepartemenTile(item);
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
