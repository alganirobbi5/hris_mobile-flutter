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
    this.divisionIds = const <int>[],
  });

  final int id;
  final String name;
  final String description;
  final int? divisionId;
  final String divisionName;
  final List<int> divisionIds;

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
    final List<int> divisionIds = <int>[];
    final dynamic rawIds = json['division_ids'] ??
        json['divisi_ids'] ??
        json['division_id_list'] ??
        json['divisi_id_list'] ??
        json['divisions'];
    void addIds(dynamic source) {
      if (source == null) return;
      if (source is List) {
        for (final dynamic v in source) {
          final int? idv = toInt(
            v is Map ? (v['id'] ?? v['division_id'] ?? v['divisi_id']) : v,
          );
          if (idv != null && idv > 0 && !divisionIds.contains(idv)) {
            divisionIds.add(idv);
          }
        }
        return;
      }
      if (source is Map) {
        addIds(source['ids'] ?? source['data'] ?? source['division_ids'] ?? source['divisi_ids']);
        return;
      }
      final String trimmed = source.toString().trim();
      if (trimmed.isEmpty || trimmed.toLowerCase() == 'null') return;
      if (trimmed.startsWith('[')) {
        try {
          addIds(jsonDecode(trimmed));
          return;
        } catch (_) {}
      }
      for (final String part in trimmed.split(RegExp(r'[,;|]'))) {
        final int? idv = toInt(part);
        if (idv != null && idv > 0 && !divisionIds.contains(idv)) {
          divisionIds.add(idv);
        }
      }
    }
    addIds(rawIds);
    final dynamic rawDivisionId =
        json['division_id'] ?? json['divisi_id'] ?? json['parent_division_id'];
    final int? divisionId = toInt(rawDivisionId);
    addIds(rawDivisionId);
    if (divisionId != null && divisionId > 0 && !divisionIds.contains(divisionId)) {
      divisionIds.add(divisionId);
    }
    final String divisionName = toText(json['division_name'] ??
        json['nama_divisi'] ??
        json['divisi_name'] ??
        json['division']);
    return _OrgItem(
      id: id,
      name: name,
      description: description,
      divisionId: divisionIds.isNotEmpty ? divisionIds.first : divisionId,
      divisionName: divisionName,
      divisionIds: divisionIds,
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
  List<_OrgItem> _jabatan = const <_OrgItem>[];
  bool _isLoading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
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
  bool get _isJabatanTab => _tabController.index == 2;
  String get _endpoint => _isDivisiTab
      ? 'divisions.php'
      : (_isJabatanTab ? 'designations.php' : 'departments.php');
  List<_OrgItem> get _activeList =>
      _isDivisiTab ? _divisi : (_isJabatanTab ? _jabatan : _departemen);
  String get _label => _isDivisiTab ? 'Divisi' : (_isJabatanTab ? 'Jabatan' : 'Departemen');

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
        _fetchItems('designations.php', token),
      ]);
      if (!mounted) return;
      setState(() {
        _divisi = results[0];
        _departemen = results[1];
        _jabatan = results[2];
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
            decoded['designations'] ??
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

  Future<List<int>> _pilihDivisi({
    required BuildContext context,
    required List<int> selectedDivisionIds,
  }) async {
    final Set<int> current = selectedDivisionIds.toSet();
    final List<int>? result = await showModalBottomSheet<List<int>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext sheetContext) {
        final TextEditingController search = TextEditingController();
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setSheetState) {
            final String query = search.text.trim().toLowerCase();
            final List<_OrgItem> filtered = _divisi
                .where((_OrgItem d) =>
                    query.isEmpty || d.name.toLowerCase().contains(query))
                .toList();
            return Padding(
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                top: 12,
                bottom: MediaQuery.of(context).viewInsets.bottom + 16,
              ),
              child: SizedBox(
                height: MediaQuery.of(context).size.height * 0.72,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Center(
                      child: Container(
                        width: 42,
                        height: 4,
                        decoration: BoxDecoration(
                          color: AppColors.border,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: <Widget>[
                        const Expanded(
                          child: Text(
                            'Pilih Divisi',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () => setSheetState(current.clear),
                          child: const Text('Reset'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: search,
                      onChanged: (_) => setSheetState(() {}),
                      decoration: InputDecoration(
                        hintText: 'Cari nama divisi...',
                        prefixIcon: const Icon(Icons.search_rounded, size: 20),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: ListView(
                        children: <Widget>[
                          for (final _OrgItem d in filtered)
                            CheckboxListTile(
                              value: current.contains(d.id),
                              controlAffinity: ListTileControlAffinity.leading,
                              title: Text(d.name),
                              onChanged: (bool? checked) {
                                setSheetState(() {
                                  if (checked == true) {
                                    current.add(d.id);
                                  } else {
                                    current.remove(d.id);
                                  }
                                });
                              },
                            ),
                          if (filtered.isEmpty)
                            const Padding(
                              padding: EdgeInsets.all(16),
                              child: Text(
                                'Divisi tidak ditemukan.',
                                style: TextStyle(color: AppColors.textSecondary),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () =>
                            Navigator.pop(sheetContext, current.toList()),
                        child: const Text('Simpan Pilihan'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
    return result ?? selectedDivisionIds;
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
  String _divisionNamesByIds(List<int> ids) {
    final List<String> names = <String>[];
    for (final int id in ids) {
      final String name = _divisionNameById(id);
      if (name.isNotEmpty) names.add(name);
    }
    return names.join(', ');
  }

  Future<void> _showForm({_OrgItem? item}) async {
    final bool isEdit = item != null;
    final bool isDivisi = _isDivisiTab;
    final bool isJabatan = _isJabatanTab;
    final String label = _label;
    final TextEditingController nameController =
        TextEditingController(text: item?.name ?? '');
    List<int> selectedDivisionIds = item == null
        ? <int>[]
        : (item.divisionIds.isNotEmpty
            ? List<int>.from(item.divisionIds)
            : (item.divisionId != null ? <int>[item.divisionId!] : <int>[]));

    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => StatefulBuilder(
        builder: (BuildContext context, StateSetter setDialogState) {
          return AlertDialog(
            insetPadding:
                const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            title: Text(
              isEdit ? 'Edit $label' : 'Tambah $label',
            ),
            content: SizedBox(
              width: MediaQuery.of(context).size.width,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    TextField(
                      controller: nameController,
                      decoration: _fieldDecoration('Nama $label'),
                    ),

                    if (!isDivisi && !isJabatan && isEdit) ...<Widget>[
                      const SizedBox(height: 14),
                      InkWell(
                        onTap: () async {
                          final List<int> picked = await _pilihDivisi(
                            context: context,
                            selectedDivisionIds: selectedDivisionIds,
                          );
                          setDialogState(() => selectedDivisionIds = picked);
                        },
                        borderRadius: BorderRadius.circular(12),
                        child: InputDecorator(
                          decoration: _fieldDecoration('Divisi').copyWith(
                            suffixIcon: const Icon(Icons.arrow_drop_down_rounded),
                          ),
                          child: Text(
                            selectedDivisionIds.isEmpty
                                ? 'Tanpa Divisi'
                                : _divisionNamesByIds(selectedDivisionIds),
                            style: TextStyle(
                              color: selectedDivisionIds.isEmpty
                                  ? AppColors.textSecondary
                                  : AppColors.textPrimary,
                            ),
                          ),
                        ),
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
    if (name.isEmpty) {
      AppToast.error('Nama ${label.toLowerCase()} wajib diisi.');
      return;
    }
    if (isJabatan) {
      final int? selfId = isEdit ? item.id : null;
      final bool duplikat = _jabatan.any(
        (_OrgItem j) =>
            j.name.trim().toLowerCase() == name.toLowerCase() &&
            (selfId == null || j.id != selfId),
      );
      if (duplikat) {
        AppToast.error('Nama jabatan sudah terdaftar.');
        return;
      }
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
        body['divisi'] = name;
      } else if (isJabatan) {
        body['title'] = name;
        body['jabatan'] = name;
      } else {
        body['departemen'] = name;
        body['department'] = name;
        final String divCsv = selectedDivisionIds.join(',');
        body['division_ids'] = selectedDivisionIds;
        body['divisi_ids'] = selectedDivisionIds;
        body['division_ids_csv'] = divCsv;
        body['divisi_ids_csv'] = divCsv;
        if (selectedDivisionIds.isNotEmpty) {
          body['division_id'] = divCsv;
          body['divisi_id'] = divCsv;
          body['primary_division_id'] = selectedDivisionIds.first;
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
          'Gagal menyimpan ${label.toLowerCase()}.',
        ));
        return;
      }
      AppToast.success(
        isEdit
            ? '$label berhasil diperbarui.'
            : '$label berhasil ditambahkan.',
      );
      await _fetchAll();
    } catch (_) {
      AppToast.error('Gagal terhubung ke server.');
    }
  }


  Future<void> _hapus(_OrgItem item) async {
    final String label = _label;
    final bool? yakin = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text('Hapus $label?'),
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
          'Gagal menghapus ${label.toLowerCase()}.',
        ));
        return;
      }
      AppToast.success('$label berhasil dihapus.');
      await _fetchAll();
    } catch (_) {
      AppToast.error('Gagal terhubung ke server.');
    }
  }

  Widget _buildDivisiTile(_OrgItem item) {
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


            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDepartemenTile(_OrgItem item) {
    final List<String> names = <String>[];
    if (item.divisionIds.isNotEmpty) {
      names.addAll(item.divisionIds.map(_divisionNameById).where((String n) => n.trim().isNotEmpty));
    }
    if (names.isEmpty && item.divisionName.isNotEmpty) {
      for (final String part in item.divisionName.split(RegExp(r'[,;|]'))) {
        final String n = part.trim();
        if (n.isNotEmpty && !names.contains(n)) names.add(n);
      }
    }
    if (names.isEmpty && item.divisionId != null) {
      final String n = _divisionNameById(item.divisionId);
      if (n.isNotEmpty) names.add(n);
    }
    final String divisiName = names.join(', ');
    return ListTile(
      title: Text(item.name),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(
          divisiName.isNotEmpty ? 'Divisi: $divisiName' : 'Tanpa Divisi',
          style: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: AppColors.primary,
            height: 1.4,
          ),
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

  Widget _buildJabatanTile(_OrgItem item) {
    return ListTile(
      title: Text(item.name),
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
    final String label = _label;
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
                Tab(text: 'Jabatan'),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      'Daftar $label',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: () => _showForm(),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      minimumSize: const Size(0, 38),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                      textStyle: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    icon: const Icon(Icons.add_rounded, size: 16),
                    label: Text('Tambah $label'),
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
                          child: ListView.separated(
                            physics: const AlwaysScrollableScrollPhysics(),
                            itemCount: items.isEmpty ? 1 : items.length,
                            separatorBuilder: (_, _) => _isDivisiTab
                                ? const SizedBox.shrink()
                                : const Divider(height: 1),
                            itemBuilder: (BuildContext context, int index) {
                              if (items.isEmpty) {
                                return Padding(
                                  padding: const EdgeInsets.only(top: 48),
                                  child: Center(
                                    child: Text(
                                      'Belum ada ${label.toLowerCase()}.',
                                      style: const TextStyle(
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ),
                                );
                              }
                              final _OrgItem item = items[index];
                              if (_isDivisiTab) return _buildDivisiTile(item);
                              if (_isJabatanTab) return _buildJabatanTile(item);
                              return _buildDepartemenTile(item);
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
















