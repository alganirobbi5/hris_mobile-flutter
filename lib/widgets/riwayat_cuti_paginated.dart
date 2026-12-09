import 'dart:async';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../services/company_option_service.dart';
import '../services/cuti_kategori.dart';
import '../services/karyawan_option_service.dart';
import '../services/pengajuan_kategori_service.dart';
import '../services/riwayat_cuti_service.dart';
import '../theme/app_theme.dart';
import '../widgets/section_card.dart';
import '../widgets/status_badge.dart';

typedef RiwayatCutiPageLoader = Future<RiwayatCutiPage> Function({
  required int page,
  required int limit,
  String? search,
  String? date,
  String? category,
  String? department,
});

typedef RiwayatDepartemenLoader = Future<List<KaryawanOption>> Function();

class RiwayatCutiPaginated extends StatefulWidget {
  const RiwayatCutiPaginated({
    super.key,
    this.pageLoader,
    this.httpClient,
    this.departmentLoader,
  });

  final RiwayatCutiPageLoader? pageLoader;
  final http.Client? httpClient;
  final RiwayatDepartemenLoader? departmentLoader;

  @override
  State<RiwayatCutiPaginated> createState() => _RiwayatCutiPaginatedState();
}

class _RiwayatCutiPaginatedState extends State<RiwayatCutiPaginated> {
  static const int _limit = 10;

  final TextEditingController _searchController = TextEditingController();

  String _search = '';
  DateTime? _selectedDate;
  String _category = 'Semua Tipe';
  List<String> _categories = CutiKategori.daftarDenganSemua;
  static const String _semuaDepartemen = 'Semua Departemen';
  String _department = _semuaDepartemen;
  List<KaryawanOption> _departments = const <KaryawanOption>[];
  int _page = 1;
  int _totalPages = 1;
  List<RiwayatCutiItem> _items = const <RiwayatCutiItem>[];
  bool _isLoading = true;
  String? _error;
  int _requestToken = 0;

  @override
  void initState() {
    super.initState();
    _muatKategori();
    CompanyOptionService.revision.addListener(_onOptionsChanged);
    _fetchDepartments();
    _fetch();
  }

  void _onOptionsChanged() {
    _muatKategori();
  }

  Future<void> _muatKategori() async {
    try {
      final List<String> hasil = await PengajuanKategoriService.cuti(
        client: widget.httpClient,
      );
      if (!mounted || hasil.isEmpty) return;
      setState(() {
        _categories = <String>['Semua Tipe', ...hasil];
        if (!_categories.contains(_category)) _category = _categories.first;
      });
    } catch (_) {
      // Daftar bawaan tetap dipakai bila server tidak tersedia.
    }
  }

  Future<void> _fetchDepartments() async {
    try {
      final List<KaryawanOption> departments = widget.departmentLoader != null
          ? await widget.departmentLoader!()
          : (await KaryawanOptionService.fetchAll(
              client: widget.httpClient,
            )).departments;
      if (!mounted) return;
      setState(() => _departments = departments);
    } catch (_) {}
  }

  @override
  void dispose() {
    CompanyOptionService.revision.removeListener(_onOptionsChanged);
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetch({int? page}) async {
    final int targetPage = page ?? _page;
    final int token = ++_requestToken;
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });

    final String? dateParam = _selectedDate == null
        ? null
        : '${_selectedDate!.year.toString().padLeft(4, '0')}-'
            '${_selectedDate!.month.toString().padLeft(2, '0')}-'
            '${_selectedDate!.day.toString().padLeft(2, '0')}';

    try {
      final RiwayatCutiPage result = widget.pageLoader != null
          ? await widget.pageLoader!(
              page: targetPage,
              limit: _limit,
              search: _search.trim().isEmpty ? null : _search.trim(),
              date: dateParam,
              category: _category,
              department:
                  _department == _semuaDepartemen ? null : _department,
            )
          : await RiwayatCutiService.fetchPaged(
              client: widget.httpClient,
              page: targetPage,
              limit: _limit,
              search: _search.trim().isEmpty ? null : _search.trim(),
              date: dateParam,
              category: _category,
              department:
                  _department == _semuaDepartemen ? null : _department,
            );
      if (!mounted || token != _requestToken) return;
      setState(() {
        _items = result.items;
        _page = result.page;
        _totalPages = result.totalPages < 1 ? 1 : result.totalPages;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted || token != _requestToken) return;
      setState(() {
        _error = 'Gagal memuat riwayat cuti';
        _isLoading = false;
      });
    }
  }

  Future<void> _pickDate() async {
    final DateTime now = DateTime.now();
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? now,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 2),
      helpText: 'Pilih tanggal riwayat cuti',
    );
    if (picked == null || !mounted) return;
    setState(() {
      _selectedDate = picked;
      _page = 1;
    });
    await _fetch(page: 1);
  }

  void _resetDate() {
    setState(() {
      _selectedDate = null;
      _page = 1;
    });
    _fetch(page: 1);
  }

  void _clearSearch() {
    _searchController.clear();
    setState(() {
      _search = '';
      _page = 1;
    });
    _fetch(page: 1);
  }

  void _changeDepartment(String? value) {
    if (value == null) return;
    setState(() {
      _department = value;
      _page = 1;
    });
    _fetch(page: 1);
  }

  void _changePage(int page) {
    if (page < 1 || page > _totalPages || page == _page) return;
    setState(() => _page = page);
    _fetch(page: page);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SectionCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              TextField(
                controller: _searchController,
                onChanged: (String value) {
                  setState(() {
                    _search = value;
                    _page = 1;
                  });
                  _fetch(page: 1);
                },
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  labelText: 'Cari Nama / Judul',
                  hintText: 'Cari nama atau judul cuti...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _search.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Bersihkan pencarian riwayat',
                          onPressed: _clearSearch,
                          icon: const Icon(Icons.close_rounded),
                        ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickDate,
                      icon: const Icon(Icons.date_range_rounded, size: 17),
                      label: Text(
                        _selectedDate == null
                            ? 'Filter Tanggal'
                            : _formatTanggal(_selectedDate!),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  if (_selectedDate != null) ...<Widget>[
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: 'Reset tanggal',
                      onPressed: _resetDate,
                      icon: const Icon(Icons.close_rounded),
                      color: AppColors.textSecondary,
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _category,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Tipe Cuti',
                  prefixIcon: Icon(Icons.category_outlined),
                ),
                items: _categories
                    .map(
                      (String value) => DropdownMenuItem<String>(
                        value: value,
                        child: Text(value, overflow: TextOverflow.ellipsis),
                      ),
                    )
                    .toList(),
                onChanged: (String? value) {
                  if (value == null) return;
                  setState(() {
                    _category = value;
                    _page = 1;
                  });
                  _fetch(page: 1);
                },
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _department,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Departemen',
                  prefixIcon: Icon(Icons.business_outlined),
                ),
                items: <String>[
                  _semuaDepartemen,
                  ..._departments.map((KaryawanOption option) => option.name),
                ]
                    .map(
                      (String value) => DropdownMenuItem<String>(
                        value: value,
                        child: Text(value, overflow: TextOverflow.ellipsis),
                      ),
                    )
                    .toList(),
                onChanged: _changeDepartment,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _buildList(),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            TextButton.icon(
              onPressed: _page > 1 ? () => _changePage(_page - 1) : null,
              icon: const Icon(Icons.chevron_left_rounded),
              label: const Text('Sebelumnya'),
            ),
            Text(
              'Hal. $_page / $_totalPages',
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: AppColors.textSecondary,
              ),
            ),
            TextButton.icon(
              onPressed: _page < _totalPages
                  ? () => _changePage(_page + 1)
                  : null,
              icon: const Icon(Icons.chevron_right_rounded),
              label: const Text('Berikutnya'),
              iconAlignment: IconAlignment.end,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildList() {
    if (_isLoading) {
      return const SectionCard(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 22),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }

    if (_error != null) {
      return SectionCard(
        child: Column(
          children: <Widget>[
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.textSecondary,
              ),
            ),
            TextButton.icon(
              onPressed: () => _fetch(),
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: const Text('Coba lagi'),
            ),
          ],
        ),
      );
    }

    if (_items.isEmpty) {
      return const SectionCard(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 22),
          child: Center(
            child: Text(
              'Belum ada riwayat cuti yang cocok',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
            ),
          ),
        ),
      );
    }

    return Column(
      children: _items
          .map(
            (RiwayatCutiItem item) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _buildItem(item),
            ),
          )
          .toList(),
    );
  }

  Widget _buildItem(RiwayatCutiItem item) {
    final Color statusColor = _statusColor(item.status);
    return SectionCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  item.type,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              StatusBadge(label: _statusLabel(item.status), color: statusColor),
            ],
          ),
          if (item.employeeName.isNotEmpty) ...<Widget>[
            const SizedBox(height: 5),
            Text(
              item.employeeName,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ],
          if (item.department.isNotEmpty) ...<Widget>[
            const SizedBox(height: 5),
            Row(
              children: <Widget>[
                const Icon(
                  Icons.business_outlined,
                  size: 13,
                  color: AppColors.textSecondary,
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    item.department,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (item.category.isNotEmpty) ...<Widget>[
            const SizedBox(height: 6),
            StatusBadge(
              label: item.category,
              color: AppColors.primary,
              icon: Icons.category_outlined,
            ),
          ],
          const SizedBox(height: 6),
          Text(
            '${_formatTanggalFromText(item.leavFrom)} - '
            '${_formatTanggalFromText(item.leavTo)}',
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
          if (CutiKategori.isSetengahHari(item.category) &&
              item.startTime.isNotEmpty &&
              item.endTime.isNotEmpty) ...<Widget>[
            const SizedBox(height: 5),
            Text(
              '${_formatJam(item.startTime)} - ${_formatJam(item.endTime)}',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
          ],
          if (item.alasan.isNotEmpty) ...<Widget>[
            const SizedBox(height: 5),
            Text(
              'Alasan: ${item.alasan}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }

  static String _statusLabel(String status) {
    final String value = status.trim().toLowerCase();
    if (value == '2' || value == 'approved' || value == 'disetujui') {
      return 'Disetujui';
    }
    if (value == '3' || value == 'rejected' || value == 'ditolak') {
      return 'Ditolak';
    }
    return 'Menunggu';
  }

  static Color _statusColor(String status) {
    switch (_statusLabel(status)) {
      case 'Disetujui':
        return AppColors.success;
      case 'Ditolak':
        return AppColors.danger;
      default:
        return AppColors.pending;
    }
  }

  static String _formatTanggal(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}/${date.year}';

  static String _formatTanggalFromText(String value) {
    final DateTime? parsed = DateTime.tryParse(value.trim());
    return parsed == null ? (value.trim().isEmpty ? '-' : value) : _formatTanggal(parsed);
  }

  static String _formatJam(String value) {
    final String trimmed = value.trim();
    final List<String> parts = trimmed.split(':');
    if (parts.length < 2) return trimmed;
    return '${parts[0].padLeft(2, '0')}:${parts[1].padLeft(2, '0')}';
  }
}
