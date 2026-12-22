import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import '../services/app_session.dart';
import '../services/karyawan_service.dart';
import '../services/struktur_company.dart';
import '../theme/app_theme.dart';
import '../widgets/animated_empty_state.dart';
import '../widgets/app_toast.dart';
import '../widgets/glass_app_bar.dart';
import '../widgets/karyawan_picker_sheet.dart';

class _OrgItem {
  const _OrgItem({
    required this.id,
    required this.name,
    this.description = '',
    this.divisionId,
    this.divisionName = '',
    this.divisionIds = const <int>[],
    this.isBod = false,
    this.headEmployeeId,
    this.headName = '',
  });

  final int id;
  final String name;
  final String description;
  final int? divisionId;
  final String divisionName;
  final List<int> divisionIds;
  final bool isBod;
  final int? headEmployeeId;
  final String headName;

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
    // Divisi adalah induk departemen: simpan satu induk utama saja agar
    // tampilan dan form tidak lagi menampilkan departemen dengan banyak divisi.
    final int? primaryDivisionId =
        divisionIds.isNotEmpty ? divisionIds.first : divisionId;
    final dynamic rawBod = json['is_bod'] ?? json['bod'];
    final bool isBod = rawBod == true ||
        rawBod == 1 ||
        rawBod?.toString().trim() == '1' ||
        rawBod?.toString().trim().toLowerCase() == 'true';
    return _OrgItem(
      id: id,
      name: name,
      description: description,
      divisionId: primaryDivisionId,
      divisionName: divisionName,
      divisionIds: primaryDivisionId != null && primaryDivisionId > 0
          ? <int>[primaryDivisionId]
          : const <int>[],
      isBod: isBod,
      headEmployeeId:
          toInt(json['head_employee_id'] ?? json['ketua_employee_id']),
      headName: toText(
        json['head_name'] ?? json['ketua_name'] ?? json['head_username'],
      ),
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
  static const List<String> _tabLabels = <String>[
    'Struktur',
    'Divisi',
    'Departemen',
    'Jabatan',
  ];
  static const Duration _slideDuration = Duration(milliseconds: 380);

  /// Anggota BOD diambil dari jabatan yang ditandai HR (is_bod).
  List<({String nama, String jabatan})> get _bod {
    final List<({String nama, String jabatan})> hasil =
        <({String nama, String jabatan})>[];
    for (final _OrgItem jabatan in _jabatan) {
      if (!jabatan.isBod) continue;
      bool adaPemegang = false;
      for (final KaryawanItem orang in _karyawan) {
        if (orang.designationId != jabatan.id) continue;
        adaPemegang = true;
        hasil.add((
          nama: orang.namaLengkap.isEmpty ? orang.username : orang.namaLengkap,
          jabatan: jabatan.name,
        ));
      }
      if (!adaPemegang) {
        hasil.add((nama: jabatan.name, jabatan: 'Jabatan BOD'));
      }
    }
    return hasil;
  }

  final PageController _pageController = PageController();
  int _activeTab = 0;
  List<_OrgItem> _divisi = const <_OrgItem>[];
  List<_OrgItem> _departemen = const <_OrgItem>[];
  List<_OrgItem> _jabatan = const <_OrgItem>[];
  List<KaryawanItem> _karyawan = const <KaryawanItem>[];
  final Set<String> _expandedStruktur = <String>{'bod'};
  int? _filterDivisiId;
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

  bool get _isStrukturTab => _activeTab == 0;
  bool get _isDivisiTab => _activeTab == 1;
  bool get _isJabatanTab => _activeTab == 3;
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
      List<KaryawanItem> karyawan = const <KaryawanItem>[];
      try {
        karyawan = await KaryawanService.fetchAll();
      } catch (_) {
        // Data karyawan gagal dimuat tidak boleh menggagalkan struktur.
      }
      if (!mounted) return;
      setState(() {
        _divisi = results[0];
        _departemen = results[1];
        _jabatan = results[2];
        _karyawan = karyawan;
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
    int? current =
        selectedDivisionIds.isNotEmpty ? selectedDivisionIds.first : null;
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
                                  'Pilih Divisi Induk',
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                Text(
                                  current == null
                                      ? 'Belum ada divisi induk dipilih'
                                      : 'Divisi induk: ${_divisionNameById(current)}',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (current != null)
                            TextButton(
                              onPressed: () =>
                                  setSheetState(() => current = null),
                              child: const Text('Kosongkan'),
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
                                final bool selected = current == d.id;
                                return GestureDetector(
                                  onTap: () => setSheetState(() {
                                    current = selected ? null : d.id;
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
                          onPressed: () => Navigator.pop(
                            sheetContext,
                            current == null ? <int>[] : <int>[current!],
                          ),
                          child: Text(
                            current == null
                                ? 'Tanpa Divisi'
                                : 'Simpan Divisi',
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

  Future<List<int>> _pilihDepartemen({
    required BuildContext context,
    required List<int> selectedDepartmentIds,
  }) async {
    final Set<int> current = selectedDepartmentIds.toSet();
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
            final List<_OrgItem> filtered = _departemen
                .where(
                  (_OrgItem d) =>
                      query.isEmpty || d.name.toLowerCase().contains(query),
                )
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
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          const Text(
                            'Pilih Departemen',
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
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                      child: TextField(
                        controller: search,
                        onChanged: (_) => setSheetState(() {}),
                        decoration: InputDecoration(
                          hintText: 'Cari nama departemen...',
                          prefixIcon:
                              const Icon(Icons.search_rounded, size: 20),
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
                                'Departemen tidak ditemukan.',
                                style:
                                    TextStyle(color: AppColors.textSecondary),
                              ),
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                              itemCount: filtered.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 8),
                              itemBuilder: (BuildContext context, int index) {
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
                                    duration:
                                        const Duration(milliseconds: 220),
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
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: <Widget>[
                                              Text(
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
                                              if (d.divisionId != null &&
                                                  d.divisionId! > 0)
                                                Text(
                                                  'Divisi: ${_divisionNameById(d.divisionId)}',
                                                  style: const TextStyle(
                                                    fontSize: 10.5,
                                                    color: AppColors
                                                        .textSecondary,
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                        Icon(
                                          selected
                                              ? Icons.check_circle_rounded
                                              : Icons.circle_outlined,
                                          size: 20,
                                          color: selected
                                              ? AppColors.primary
                                              : AppColors.border,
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
                                ? 'Tanpa Departemen'
                                : 'Simpan ${current.length} Departemen',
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
    return result ?? selectedDepartmentIds;
  }

  /// Menyelaraskan relasi departemen–divisi setelah form divisi disimpan.
  Future<void> _syncDepartemenDivisi({
    required int divisionId,
    required List<int> selectedIds,
    required List<String> namaBaru,
  }) async {
    final String? token = await AppSession.resolveToken();

    Future<void> kirim(Map<String, dynamic> body) async {
      final http.Response response = await http
          .post(
            ApiConfig.uri('departments.php'),
            headers: ApiConfig.authHeaders(token),
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 20));
      if (!_responsSukses(response)) {
        throw Exception(
          _pesanDariRespons(response, 'Gagal memperbarui departemen.'),
        );
      }
    }

    for (final _OrgItem dept in _departemen) {
      final bool dipilih = selectedIds.contains(dept.id);
      final bool sudahDiDivisi = dept.divisionId == divisionId;
      if (dipilih && !sudahDiDivisi) {
        await kirim(<String, dynamic>{
          'action': 'update',
          'id': dept.id,
          'name': dept.name,
          'departemen': dept.name,
          'division_ids': <int>[divisionId],
          'divisi_ids': <int>[divisionId],
          'division_id': divisionId,
        });
      } else if (!dipilih && sudahDiDivisi) {
        await kirim(<String, dynamic>{
          'action': 'update',
          'id': dept.id,
          'name': dept.name,
          'departemen': dept.name,
          'division_ids': <int>[],
          'divisi_ids': <int>[],
          'division_id': 0,
        });
      }
    }

    for (final String nama in namaBaru) {
      await kirim(<String, dynamic>{
        'action': 'create',
        'name': nama,
        'departemen': nama,
        'division_ids': <int>[divisionId],
        'divisi_ids': <int>[divisionId],
        'division_id': divisionId,
      });
    }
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
  String _ketuaDivisi(int id) {
    for (final _OrgItem d in _divisi) {
      if (d.id == id && d.headName.trim().isNotEmpty) return d.headName.trim();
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
    final TextEditingController departemenBaruController =
        TextEditingController();
    List<int> selectedDivisionIds = <int>[];
    List<int> selectedDepartmentIds = <int>[];
    final List<String> departemenBaru = <String>[];
    bool isBod = item?.isBod ?? false;
    int? selectedHeadId = item?.headEmployeeId;
    String headNama = item?.headName ?? '';
    if (isDivisi && isEdit && item.id > 0) {
      selectedDepartmentIds = _departemen
          .where(
            (_OrgItem d) =>
                d.divisionId == item.id || d.divisionIds.contains(item.id),
          )
          .map((_OrgItem d) => d.id)
          .toList();
    }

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
                    if (isDivisi) ...<Widget>[
                      const SizedBox(height: 14),
                      InkWell(
                        onTap: () async {
                          final KaryawanItem? dipilih =
                              await showKaryawanPicker(
                            context,
                            items: _karyawan,
                            title: 'Pilih Ketua Divisi',
                            subtitle:
                                'Cari nama, username, atau NIK karyawan.',
                          );
                          if (dipilih == null) return;
                          setDialogState(() {
                            selectedHeadId = dipilih.id;
                            headNama = dipilih.namaLengkap.isEmpty
                                ? dipilih.username
                                : dipilih.namaLengkap;
                          });
                        },
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 13,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.field,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: headNama.isEmpty
                                  ? Colors.transparent
                                  : AppColors.primary.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Row(
                            children: <Widget>[
                              const Icon(
                                Icons.badge_outlined,
                                size: 19,
                                color: AppColors.textSecondary,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  headNama.isEmpty
                                      ? 'Pilih Ketua Divisi'
                                      : headNama,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: headNama.isEmpty
                                        ? FontWeight.w500
                                        : FontWeight.w700,
                                    color: headNama.isEmpty
                                        ? AppColors.textSecondary
                                        : AppColors.primary,
                                  ),
                                ),
                              ),
                              if (headNama.isNotEmpty)
                                InkWell(
                                  onTap: () => setDialogState(() {
                                    selectedHeadId = null;
                                    headNama = '';
                                  }),
                                  child: const Icon(
                                    Icons.close_rounded,
                                    size: 18,
                                    color: AppColors.textSecondary,
                                  ),
                                )
                              else
                                const Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  color: AppColors.textSecondary,
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                    if (isJabatan) ...<Widget>[
                      const SizedBox(height: 6),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        value: isBod,
                        onChanged: (bool value) =>
                            setDialogState(() => isBod = value),
                        title: const Text(
                          'Jadikan BOD',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        subtitle: const Text(
                          'Jabatan ini tampil sebagai Board of Directors pada Struktur Company.',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                    if (isDivisi && isEdit) ...<Widget>[
                      const SizedBox(height: 14),
                      const Text(
                        'Departemen di bawah divisi ini',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      InkWell(
                        onTap: () async {
                          final List<int> picked = await _pilihDepartemen(
                            context: context,
                            selectedDepartmentIds: selectedDepartmentIds,
                          );
                          setDialogState(
                            () => selectedDepartmentIds = picked,
                          );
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
                              color: selectedDepartmentIds.isEmpty
                                  ? Colors.transparent
                                  : AppColors.primary.withValues(alpha: 0.35),
                              width: 1.2,
                            ),
                          ),
                          child: Row(
                            children: <Widget>[
                              const Icon(
                                Icons.apartment_outlined,
                                size: 19,
                                color: AppColors.textSecondary,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  selectedDepartmentIds.isEmpty
                                      ? 'Pilih Departemen'
                                      : '${selectedDepartmentIds.length} departemen dipilih',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: selectedDepartmentIds.isEmpty
                                        ? FontWeight.w500
                                        : FontWeight.w700,
                                    color: selectedDepartmentIds.isEmpty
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
                      const SizedBox(height: 10),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: TextField(
                              controller: departemenBaruController,
                              decoration: _fieldDecoration(
                                'Nama departemen baru',
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton.filledTonal(
                            tooltip: 'Tambah departemen',
                            onPressed: () {
                              final String nama =
                                  departemenBaruController.text.trim();
                              if (nama.isEmpty) return;
                              setDialogState(() {
                                departemenBaru.add(nama);
                                departemenBaruController.clear();
                              });
                            },
                            icon: const Icon(Icons.add_rounded),
                          ),
                        ],
                      ),
                      if (departemenBaru.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: <Widget>[
                            for (final String nama in departemenBaru)
                              Chip(
                                label: Text(nama),
                                onDeleted: () => setDialogState(
                                  () => departemenBaru.remove(nama),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ],
                    if (!isDivisi && !isJabatan && !isEdit) ...<Widget>[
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
                                      ? 'Pilih Divisi Induk'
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
    departemenBaruController.dispose();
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
        body['head_employee_id'] = selectedHeadId ?? 0;
        body['ketua_employee_id'] = selectedHeadId ?? 0;
      } else if (isJabatan) {
        body['title'] = name;
        body['jabatan'] = name;
        body['is_bod'] = isBod ? 1 : 0;
      } else {
        body['departemen'] = name;
        body['department'] = name;
        if (!isEdit) {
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
      if (isDivisi && isEdit) {
        await _syncDepartemenDivisi(
          divisionId: item.id,
          selectedIds: selectedDepartmentIds,
          namaBaru: departemenBaru,
        );
      }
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
                        ] else if (isJabatan && item.isBod) ...<Widget>[
                          const SizedBox(height: 5),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.blue.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: const Text(
                              'BOD',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: AppColors.blue,
                              ),
                            ),
                          ),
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
                        if (isDivisi && item.headName.trim().isNotEmpty) ...<Widget>[
                          const SizedBox(height: 3),
                          Text(
                            'Ketua: ${item.headName}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppColors.primary,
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
    String nama = '';
    final int? primary = item.divisionId ??
        (item.divisionIds.isNotEmpty ? item.divisionIds.first : null);
    if (primary != null && primary > 0) {
      nama = _divisionNameById(primary);
    }
    if (nama.isEmpty && item.divisionName.isNotEmpty) {
      nama = item.divisionName.split(RegExp(r'[,;|]')).first.trim();
    }
    if (nama.isEmpty) {
      return const Text(
        'Tanpa Divisi',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: AppColors.textSecondary,
        ),
      );
    }
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: <Widget>[
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.07),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            nama,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: AppColors.primary,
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
      appBar: const GlassAppBar(title: Text('Struktur Company')),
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
            if (!_isStrukturTab)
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
                  for (int i = 0; i < _tabLabels.length; i++) _buildTabPage(i),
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
                  'Struktur Company',
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                SizedBox(height: 3),
                Text(
                  'BOD, divisi, departemen, jabatan, dan karyawan perusahaan',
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
        final int jumlahTab = _tabLabels.length;
        final double tabWidth = (constraints.maxWidth - 8) / jumlahTab;
        final double alignmentX = jumlahTab <= 1
            ? 0
            : -1 + _activeTab * 2 / (jumlahTab - 1);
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
                alignment: Alignment(alignmentX, 0),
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
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: _activeTab == i
                                  ? Colors.white
                                  : AppColors.textSecondary,
                            ),
                            child: Text(
                              _tabLabels[i],
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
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

  // ---------------------------------------------------------------------
  // Struktur Company (BOD -> Divisi -> Departemen -> Jabatan -> Karyawan)
  // ---------------------------------------------------------------------

  /// Menyusun pohon organisasi dari master divisi, departemen, jabatan, dan
  /// karyawan. Data yang relasinya belum lengkap tetap ditampilkan pada
  /// kelompok "Tanpa Divisi"/"Tanpa Departemen" agar tidak hilang.
  List<StrukturDivisi> get _struktur => StrukturCompany.build(
        divisi: <StrukturUnit>[
          for (final _OrgItem item in _divisi)
            StrukturUnit(id: item.id, name: item.name),
        ],
        departemen: <StrukturUnit>[
          for (final _OrgItem item in _departemen)
            StrukturUnit(
              id: item.id,
              name: item.name,
              divisionIds: item.divisionIds,
            ),
        ],
        jabatan: <StrukturUnit>[
          for (final _OrgItem item in _jabatan)
            StrukturUnit(id: item.id, name: item.name),
        ],
        karyawan: <StrukturEmployeeInput>[
          for (final KaryawanItem item in _karyawan)
            StrukturEmployeeInput.fromKaryawan(item),
        ],
      );

  String _divisiKey(StrukturDivisi divisi) => 'div:${divisi.id}:${divisi.nama}';

  String _departemenKey(
    StrukturDivisi divisi,
    StrukturDepartemen dept,
  ) =>
      'dept:${divisi.id}:${dept.id}:${dept.nama}';

  String _jabatanKey(StrukturDepartemen dept, StrukturJabatan jabatan) =>
      'jab:${dept.id}:${jabatan.id}:${jabatan.nama}';

  void _toggleStruktur(String key) {
    setState(() {
      if (!_expandedStruktur.remove(key)) _expandedStruktur.add(key);
    });
  }

  Widget _buildStrukturTab() {
    if (_isLoading && _divisi.isEmpty) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            CircularProgressIndicator(color: AppColors.primary),
            SizedBox(height: 14),
            Text(
              'Memuat struktur perusahaan...',
              style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
            ),
          ],
        ),
      );
    }
    if (_error != null && _divisi.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(Icons.cloud_off_rounded,
                  color: AppColors.danger, size: 40),
              const SizedBox(height: 12),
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

    final List<StrukturDivisi> struktur = _struktur;
    final List<StrukturDivisi> tampil = _filterDivisiId == null
        ? struktur
        : struktur
            .where((StrukturDivisi d) => d.id == _filterDivisiId)
            .toList();

    return RefreshIndicator(
      onRefresh: _fetchAll,
      color: AppColors.primary,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 110),
        children: <Widget>[
          _buildRingkasanStruktur(struktur),
          const SizedBox(height: 12),
          _buildFilterDivisi(struktur),
          if (struktur.isNotEmpty) const SizedBox(height: 12),
          _buildBodNode(tampil),
        ],
      ),
    );
  }

  Widget _buildRingkasanStruktur(List<StrukturDivisi> struktur) {
    int jumlahDepartemen = 0;
    int jumlahJabatan = 0;
    int jumlahKaryawan = 0;
    for (final StrukturDivisi divisi in struktur) {
      jumlahDepartemen += divisi.departemen.length;
      for (final StrukturDepartemen dept in divisi.departemen) {
        jumlahJabatan += dept.jabatan.length;
        jumlahKaryawan += dept.jumlahKaryawan;
      }
    }
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: <Widget>[
        _buildStatChip(
          Icons.account_tree_rounded,
          '${struktur.length} Divisi',
          AppColors.primary,
        ),
        _buildStatChip(
          Icons.apartment_rounded,
          '$jumlahDepartemen Departemen',
          AppColors.success,
        ),
        _buildStatChip(
          Icons.badge_outlined,
          '$jumlahJabatan Jabatan',
          AppColors.blue,
        ),
        _buildStatChip(
          Icons.people_outline_rounded,
          '$jumlahKaryawan Karyawan',
          AppColors.warning,
        ),
      ],
    );
  }

  Widget _buildStatChip(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.18)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterDivisi(List<StrukturDivisi> struktur) {
    if (struktur.length <= 1) return const SizedBox.shrink();
    Widget chip(String label, bool aktif, VoidCallback onTap) {
      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: GestureDetector(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: aktif ? AppColors.primary : AppColors.surface,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: aktif ? AppColors.primary : AppColors.border,
              ),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: aktif ? Colors.white : AppColors.textSecondary,
              ),
            ),
          ),
        ),
      );
    }

    return SizedBox(
      height: 32,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: <Widget>[
          chip(
            'Semua Divisi',
            _filterDivisiId == null,
            () => setState(() => _filterDivisiId = null),
          ),
          for (final StrukturDivisi divisi in struktur)
            chip(
              divisi.nama,
              _filterDivisiId == divisi.id,
              () => setState(() {
                _filterDivisiId =
                    _filterDivisiId == divisi.id ? null : divisi.id;
                _expandedStruktur.add(_divisiKey(divisi));
              }),
            ),
        ],
      ),
    );
  }

  Widget _buildBodNode(List<StrukturDivisi> divisi) {
    final bool expanded = _expandedStruktur.contains('bod');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: AppColors.primaryGradient,
            borderRadius: BorderRadius.circular(20),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: AppColors.primary.withValues(alpha: 0.22),
                blurRadius: 20,
                offset: const Offset(0, 9),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.groups_rounded,
                      color: Colors.white,
                      size: 21,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Board of Directors (BOD)',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Pimpinan tertinggi perusahaan',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.white70,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: expanded ? 'Tutup struktur' : 'Buka struktur',
                    onPressed: () => _toggleStruktur('bod'),
                    icon: AnimatedRotation(
                      turns: expanded ? 0.5 : 0,
                      duration: const Duration(milliseconds: 200),
                      child: const Icon(
                        Icons.expand_more_rounded,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (_bod.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 4),
                  child: Text(
                    'Belum ada jabatan BOD. Tandai jabatan sebagai BOD di tab Jabatan.',
                    style: TextStyle(fontSize: 11, color: Colors.white70),
                  ),
                )
              else
                for (final ({String nama, String jabatan}) person in _bod)
                  _buildBodPerson(person.nama, person.jabatan),
            ],
          ),
        ),
        if (expanded)
          _buildTreeChildren(
            divisi.isEmpty
                ? <Widget>[
                    _buildCatatanKosong('Belum ada divisi terdaftar.'),
                  ]
                : <Widget>[
                    for (final StrukturDivisi item in divisi)
                      _buildDivisiNode(item),
                  ],
          ),
      ],
    );
  }

  Widget _buildBodPerson(String nama, String jabatan) {
    final String inisial = nama
        .split(RegExp(r'\s+'))
        .where((String part) => part.isNotEmpty)
        .map((String part) => part.substring(0, 1))
        .take(2)
        .join()
        .toUpperCase();
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Row(
        children: <Widget>[
          CircleAvatar(
            radius: 15,
            backgroundColor: Colors.white.withValues(alpha: 0.22),
            child: Text(
              inisial.isEmpty ? '?' : inisial,
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  nama,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                Text(
                  jabatan,
                  style: const TextStyle(
                    fontSize: 11,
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

  Widget _buildDivisiNode(StrukturDivisi divisi) {
    final String key = _divisiKey(divisi);
    final bool expanded = _expandedStruktur.contains(key);
    final String ketua = _ketuaDivisi(divisi.id);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _buildNodeCard(
          icon: Icons.account_tree_rounded,
          accent: AppColors.primary,
          title: divisi.nama,
          subtitle: <String>[
            if (ketua.isNotEmpty) 'Ketua: $ketua',
            '${divisi.departemen.length} departemen',
            '${divisi.jumlahKaryawan} karyawan',
          ].join(' • '),
          expanded: expanded,
          onToggle: () => _toggleStruktur(key),
        ),
        if (expanded)
          _buildTreeChildren(
            divisi.departemen.isEmpty
                ? <Widget>[
                    _buildCatatanKosong('Belum ada departemen di divisi ini.'),
                  ]
                : <Widget>[
                    for (final StrukturDepartemen dept in divisi.departemen)
                      _buildDepartemenNode(divisi, dept),
                  ],
          ),
      ],
    );
  }

  Widget _buildDepartemenNode(
    StrukturDivisi divisi,
    StrukturDepartemen dept,
  ) {
    final String key = _departemenKey(divisi, dept);
    final bool expanded = _expandedStruktur.contains(key);
    final String induk = divisi.nama.trim().isEmpty
        ? 'Tanpa Divisi'
        : divisi.nama;
    final int jumlahJabatan = dept.jabatan.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _buildNodeCard(
          icon: Icons.apartment_rounded,
          accent: AppColors.success,
          title: dept.nama,
          subtitle: 'Divisi induk: $induk',
          trailing: '${dept.jumlahKaryawan} karyawan',
          expanded: expanded,
          onToggle: () => _toggleStruktur(key),
          chips: <String>[
            '$jumlahJabatan jabatan',
          ],
        ),
        if (expanded)
          _buildTreeChildren(
            dept.jabatan.isEmpty
                ? <Widget>[
                    _buildCatatanKosong(
                      'Belum ada jabatan/karyawan di departemen ini.',
                    ),
                  ]
                : <Widget>[
                    for (final StrukturJabatan jabatan in dept.jabatan)
                      _buildJabatanNode(dept, jabatan),
                  ],
          ),
      ],
    );
  }

  Widget _buildJabatanNode(
    StrukturDepartemen dept,
    StrukturJabatan jabatan,
  ) {
    final String key = _jabatanKey(dept, jabatan);
    final bool expanded = _expandedStruktur.contains(key);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _buildNodeCard(
          icon: Icons.badge_outlined,
          accent: AppColors.blue,
          title: jabatan.nama,
          subtitle:
              '${jabatan.karyawan.length} karyawan',
          expanded: expanded,
          onToggle: () => _toggleStruktur(key),
        ),
        if (expanded)
          _buildTreeChildren(
            <Widget>[
              for (final StrukturKaryawan karyawan in jabatan.karyawan)
                _buildKaryawanRow(karyawan),
            ],
          ),
      ],
    );
  }

  Widget _buildNodeCard({
    required IconData icon,
    required Color accent,
    required String title,
    required String subtitle,
    required bool expanded,
    required VoidCallback onToggle,
    String? trailing,
    List<String> chips = const <String>[],
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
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
          onTap: onToggle,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
            child: Row(
              children: <Widget>[
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, size: 20, color: accent),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      if (chips.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 5),
                        Wrap(
                          spacing: 5,
                          runSpacing: 5,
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
                                    fontWeight: FontWeight.w600,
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
                if (trailing != null)
                  Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: Text(
                      trailing,
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                AnimatedRotation(
                  turns: expanded ? 0.5 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: const Icon(
                    Icons.expand_more_rounded,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildKaryawanRow(StrukturKaryawan karyawan) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: <Widget>[
          CircleAvatar(
            radius: 14,
            backgroundColor: AppColors.primary.withValues(alpha: 0.1),
            child: Text(
              karyawan.inisial,
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                color: AppColors.primary,
              ),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              karyawan.nama,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          if (!karyawan.aktif)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.danger.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(999),
              ),
              child: const Text(
                'Nonaktif',
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.danger,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTreeChildren(List<Widget> children) {
    return Padding(
      padding: const EdgeInsets.only(left: 14, bottom: 4),
      child: Container(
        padding: const EdgeInsets.only(left: 12, top: 2),
        decoration: const BoxDecoration(
          border: Border(
            left: BorderSide(color: AppColors.border, width: 1.5),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    );
  }

  Widget _buildCatatanKosong(String pesan) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      child: Text(
        pesan,
        style: const TextStyle(
          fontSize: 11.5,
          color: AppColors.textSecondary,
        ),
      ),
    );
  }

  Widget _buildTabPage(int tabIndex) {
    if (tabIndex == 0) return _buildStrukturTab();
    final int crudIndex = tabIndex - 1;
    final List<_OrgItem> items = crudIndex == 0
        ? _divisi
        : (crudIndex == 2 ? _jabatan : _departemen);
    final String label = crudIndex == 0
        ? 'divisi'
        : (crudIndex == 2 ? 'jabatan' : 'departemen');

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
                  emoji: crudIndex == 0
                      ? '🗂️'
                      : (crudIndex == 2 ? '🪪' : '🏢'),
                ),
              ],
            )
          : ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 110),
              itemCount: items.length,
              itemBuilder: (BuildContext context, int index) {
                return _buildItemCard(items[index], crudIndex);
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
















