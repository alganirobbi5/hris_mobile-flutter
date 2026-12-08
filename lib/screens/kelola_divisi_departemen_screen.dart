import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import '../services/app_session.dart';
import '../theme/app_theme.dart';
import '../widgets/animated_empty_state.dart';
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
    extends State<KelolaDivisiDepartemenScreen> {
  static const List<String> _tabLabels = <String>['Divisi', 'Departemen', 'Jabatan'];
  static const Duration _slideDuration = Duration(milliseconds: 380);

  final PageController _pageController = PageController();
  int _activeTab = 0;
  List<_OrgItem> _divisi = const <_OrgItem>[];
  List<_OrgItem> _departemen = const <_OrgItem>[];
  List<_OrgItem> _jabatan = const <_OrgItem>[];
  bool _isLoading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fetchAll();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _selectTab(int index) {
    if (index == _activeTab) return;
    setState(() => _activeTab = index);
    _pageController.animateToPage(
      index,
      duration: _slideDuration,
      curve: Curves.easeOutCubic,
    );
  }

  bool get _isDivisiTab => _activeTab == 0;
  bool get _isJabatanTab => _activeTab == 2;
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
      labelStyle: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: AppColors.textSecondary,
      ),
      filled: true,
      fillColor: AppColors.field,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Colors.transparent),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.4),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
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
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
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
                bottom: MediaQuery.of(context).viewInsets.bottom,
              ),
              child: SizedBox(
                height: MediaQuery.of(context).size.height * 0.78,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const SizedBox(height: 10),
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
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 12, 0),
                      child: Row(
                        children: <Widget>[
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.09),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.account_tree_rounded,
                              size: 20,
                              color: AppColors.primary,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                const Text(
                                  'Pilih Divisi',
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                Text(
                                  '${current.length} dipilih',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: () => setSheetState(current.clear),
                            child: const Text('Reset'),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                      child: TextField(
                        controller: search,
                        onChanged: (_) => setSheetState(() {}),
                        decoration: InputDecoration(
                          hintText: 'Cari nama divisi...',
                          prefixIcon: const Icon(Icons.search_rounded, size: 20),
                          filled: true,
                          fillColor: AppColors.field,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: const BorderSide(
                              color: AppColors.primary,
                              width: 1.3,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: filtered.isEmpty
                          ? const Center(
                              child: Text(
                                'Divisi tidak ditemukan.',
                                style: TextStyle(color: AppColors.textSecondary),
                              ),
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                              itemCount: filtered.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 8),
                              itemBuilder: (
                                BuildContext context,
                                int index,
                              ) {
                                final _OrgItem d = filtered[index];
                                final bool selected = current.contains(d.id);
                                return GestureDetector(
                                  onTap: () => setSheetState(() {
                                    if (selected) {
                                      current.remove(d.id);
                                    } else {
                                      current.add(d.id);
                                    }
                                  }),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 220),
                                    curve: Curves.easeOut,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 13,
                                    ),
                                    decoration: BoxDecoration(
                                      color: selected
                                          ? AppColors.primary
                                              .withValues(alpha: 0.06)
                                          : AppColors.field,
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: selected
                                            ? AppColors.primary
                                                .withValues(alpha: 0.45)
                                            : Colors.transparent,
                                        width: 1.2,
                                      ),
                                    ),
                                    child: Row(
                                      children: <Widget>[
                                        Expanded(
                                          child: Text(
                                            d.name,
                                            style: TextStyle(
                                              fontSize: 13.5,
                                              fontWeight: selected
                                                  ? FontWeight.w700
                                                  : FontWeight.w500,
                                              color: selected
                                                  ? AppColors.primary
                                                  : AppColors.textPrimary,
                                            ),
                                          ),
                                        ),
                                        AnimatedSwitcher(
                                          duration: const Duration(
                                            milliseconds: 180,
                                          ),
                                          transitionBuilder: (
                                            Widget child,
                                            Animation<double> animation,
                                          ) =>
                                              ScaleTransition(
                                            scale: animation,
                                            child: child,
                                          ),
                                          child: selected
                                              ? const Icon(
                                                  Icons.check_circle_rounded,
                                                  key: ValueKey<String>('cek'),
                                                  size: 20,
                                                  color: AppColors.primary,
                                                )
                                              : const Icon(
                                                  Icons.circle_outlined,
                                                  key: ValueKey<String>('kosong'),
                                                  size: 20,
                                                  color: AppColors.border,
                                                ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                      child: SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          onPressed: () =>
                              Navigator.pop(sheetContext, current.toList()),
                          child: Text(
                            current.isEmpty
                                ? 'Tanpa Divisi'
                                : 'Simpan ${current.length} Divisi',
                          ),
                        ),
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
            backgroundColor: AppColors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            titlePadding: const EdgeInsets.fromLTRB(22, 22, 22, 0),
            contentPadding: const EdgeInsets.fromLTRB(22, 16, 22, 0),
            actionsPadding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            title: Row(
              children: <Widget>[
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.09),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(
                    isDivisi
                        ? Icons.account_tree_rounded
                        : (isJabatan
                            ? Icons.badge_outlined
                            : Icons.apartment_rounded),
                    size: 21,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        isEdit ? 'Edit $label' : 'Tambah $label',
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        isEdit
                            ? 'Perbarui data $label'
                            : 'Lengkapi data $label baru',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    TextField(
                      controller: nameController,
                      autofocus: !isEdit,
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
                        borderRadius: BorderRadius.circular(14),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 13,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.field,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: selectedDivisionIds.isEmpty
                                  ? Colors.transparent
                                  : AppColors.primary.withValues(alpha: 0.35),
                              width: 1.2,
                            ),
                          ),
                          child: Row(
                            children: <Widget>[
                              const Icon(
                                Icons.account_tree_outlined,
                                size: 19,
                                color: AppColors.textSecondary,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  selectedDivisionIds.isEmpty
                                      ? 'Tanpa Divisi'
                                      : _divisionNamesByIds(
                                          selectedDivisionIds),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: selectedDivisionIds.isEmpty
                                        ? FontWeight.w500
                                        : FontWeight.w700,
                                    color: selectedDivisionIds.isEmpty
                                        ? AppColors.textSecondary
                                        : AppColors.primary,
                                  ),
                                ),
                              ),
                              const Icon(
                                Icons.keyboard_arrow_down_rounded,
                                color: AppColors.textSecondary,
                              ),
                            ],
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
                style: FilledButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () => Navigator.pop(dialogContext, true),
                child: Text(isEdit ? 'Simpan Perubahan' : 'Tambah $label'),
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

  Widget _buildItemCard(_OrgItem item, int tabIndex) {
    final bool isDivisi = tabIndex == 0;
    final bool isJabatan = tabIndex == 2;
    final IconData icon = isDivisi
        ? Icons.account_tree_rounded
        : (isJabatan ? Icons.badge_outlined : Icons.apartment_rounded);
    final Color accent = isDivisi
        ? AppColors.primary
        : (isJabatan ? AppColors.blue : AppColors.success);

    return _SlideIn(
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.border),
          boxShadow: const <BoxShadow>[
            BoxShadow(
              color: Color(0x0A0F172A),
              blurRadius: 14,
              offset: Offset(0, 6),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => _showForm(item: item),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(icon, color: accent, size: 21),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          item.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        if (!isDivisi && !isJabatan) ...<Widget>[
                          const SizedBox(height: 5),
                          _buildDivisionChips(item),
                        ] else if (isDivisi && item.description.isNotEmpty) ...<Widget>[
                          const SizedBox(height: 3),
                          Text(
                            item.description,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.5,
                              height: 1.4,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  _buildIconAction(
                    icon: Icons.edit_outlined,
                    color: AppColors.primary,
                    tooltip: 'Edit',
                    onTap: () => _showForm(item: item),
                  ),
                  _buildIconAction(
                    icon: Icons.delete_outline_rounded,
                    color: AppColors.danger,
                    tooltip: 'Hapus',
                    onTap: () => _hapus(item),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDivisionChips(_OrgItem item) {
    final List<String> names = <String>[];
    if (item.divisionIds.isNotEmpty) {
      names.addAll(
        item.divisionIds
            .map(_divisionNameById)
            .where((String n) => n.trim().isNotEmpty),
      );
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
    if (names.isEmpty) {
      return const Text(
        'Tanpa Divisi',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: AppColors.textSecondary,
        ),
      );
    }
    final List<String> tampil = names.take(3).toList();
    final int sisa = names.length - tampil.length;
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: <Widget>[
        for (final String name in tampil)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.07),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              name,
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
          ),
        if (sisa > 0)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: AppColors.field,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              '+$sisa',
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: AppColors.textSecondary,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildIconAction({
    required IconData icon,
    required Color color,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onTap,
      iconSize: 18,
      visualDensity: VisualDensity.compact,
      style: IconButton.styleFrom(
        foregroundColor: color,
        backgroundColor: color.withValues(alpha: 0.07),
        minimumSize: const Size(34, 34),
        padding: EdgeInsets.zero,
      ),
      icon: Icon(icon),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const GlassAppBar(title: Text('Kelola Divisi & Departemen')),
      body: SafeArea(
        top: false,
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              child: _buildHeader(),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: _buildSegmentedTabs(),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 16, 6),
              child: _buildToolbar(),
            ),
            Expanded(
              child: PageView(
                controller: _pageController,
                physics: const NeverScrollableScrollPhysics(),
                onPageChanged: (int index) {
                  if (index != _activeTab) {
                    setState(() => _activeTab = index);
                  }
                },
                children: <Widget>[
                  _buildTabPage(0),
                  _buildTabPage(1),
                  _buildTabPage(2),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: AppColors.primaryGradient,
        borderRadius: BorderRadius.circular(22),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.22),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(15),
            ),
            child: const Icon(
              Icons.account_tree_rounded,
              color: Colors.white,
              size: 25,
            ),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Struktur Organisasi',
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                SizedBox(height: 3),
                Text(
                  'Kelola divisi, departemen, dan jabatan perusahaan',
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.4,
                    color: Colors.white70,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSegmentedTabs() {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double tabWidth = (constraints.maxWidth - 8) / 3;
        return Container(
          height: 46,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: Stack(
            children: <Widget>[
              AnimatedAlign(
                alignment: Alignment(-1 + _activeTab.toDouble(), 0),
                duration: const Duration(milliseconds: 320),
                curve: Curves.easeOutCubic,
                child: Container(
                  width: tabWidth,
                  height: 38,
                  decoration: BoxDecoration(
                    gradient: AppColors.primaryGradient,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: AppColors.primary.withValues(alpha: 0.25),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                ),
              ),
              Row(
                children: <Widget>[
                  for (int i = 0; i < _tabLabels.length; i++)
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _selectTab(i),
                        child: Center(
                          child: AnimatedDefaultTextStyle(
                            duration: const Duration(milliseconds: 220),
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: _activeTab == i
                                  ? Colors.white
                                  : AppColors.textSecondary,
                            ),
                            child: Text(_tabLabels[i]),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildToolbar() {
    final String label = _label;
    final int count = _activeList.length;
    return Row(
      children: <Widget>[
        Text(
          'Daftar $label',
          style: const TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            '$count',
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: AppColors.primary,
            ),
          ),
        ),
        const Spacer(),
        FilledButton.icon(
          onPressed: () => _showForm(),
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            minimumSize: const Size(0, 38),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            visualDensity: VisualDensity.compact,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            textStyle: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          icon: const Icon(Icons.add_rounded, size: 17),
          label: const Text('Tambah'),
        ),
      ],
    );
  }

  Widget _buildTabPage(int tabIndex) {
    final List<_OrgItem> items = tabIndex == 0
        ? _divisi
        : (tabIndex == 2 ? _jabatan : _departemen);
    final String label = tabIndex == 0
        ? 'divisi'
        : (tabIndex == 2 ? 'jabatan' : 'departemen');

    if (_isLoading && items.isEmpty) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            CircularProgressIndicator(color: AppColors.primary),
            SizedBox(height: 14),
            Text(
              'Memuat data organisasi...',
              style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
            ),
          ],
        ),
      );
    }
    if (_error != null && items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: AppColors.danger.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: const Icon(
                  Icons.cloud_off_rounded,
                  color: AppColors.danger,
                  size: 28,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _fetchAll,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Muat Ulang'),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _fetchAll,
      color: AppColors.primary,
      child: items.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: <Widget>[
                const SizedBox(height: 40),
                AnimatedEmptyState(
                  message: 'Belum ada $label.',
                  description:
                      'Tambahkan $label pertama lewat tombol di atas.',
                  emoji: tabIndex == 0
                      ? '🗂️'
                      : (tabIndex == 2 ? '🪪' : '🏢'),
                ),
              ],
            )
          : ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 110),
              itemCount: items.length,
              itemBuilder: (BuildContext context, int index) {
                return _buildItemCard(items[index], tabIndex);
              },
            ),
    );
  }
}

class _SlideIn extends StatefulWidget {
  const _SlideIn({required this.child});

  final Widget child;

  @override
  State<_SlideIn> createState() => _SlideInState();
}

class _SlideInState extends State<_SlideIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  )..forward();
  late final Animation<double> _opacity = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOut,
  );
  late final Animation<Offset> _offset = Tween<Offset>(
    begin: const Offset(0.06, 0),
    end: Offset.zero,
  ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(position: _offset, child: widget.child),
    );
  }
}
















