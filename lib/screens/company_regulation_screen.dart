import 'dart:async';
import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

import '../config/api_config.dart';
import '../services/app_session.dart';
import '../services/employee_request.dart';
import '../theme/app_theme.dart';
import '../widgets/app_refresh_indicator.dart';
import '../widgets/app_toast.dart';
import '../widgets/company_regulation_card.dart';
import '../widgets/glass_app_bar.dart';
import '../widgets/lampiran_preview.dart';
import 'detail_company_regulation_screen.dart';

class _DivisionOption {
  const _DivisionOption({required this.id, required this.name});

  final int id;
  final String name;
}

class CompanyRegulationScreen extends StatefulWidget {
  const CompanyRegulationScreen({super.key});

  @override
  State<CompanyRegulationScreen> createState() => _CompanyRegulationScreenState();
}

class _CompanyRegulationScreenState extends State<CompanyRegulationScreen> {
  bool _isLoading = true;
  String? _error;
  bool _isHr = false;
  String _divisiFilter = 'Semua Divisi';
  String _kategoriFilter = 'Semua';
  String _search = '';
  final TextEditingController _searchController = TextEditingController();
  List<String> _divisiList = const <String>['Semua Divisi'];
  List<_DivisionOption> _divisiOptions = const <_DivisionOption>[];
  List<Map<String, dynamic>> _documents = const <Map<String, dynamic>>[];

  final List<String> _kategoriList = const <String>[
    'Semua',
    'SOP',
    'Kebijakan',
    'Memo Internal',
    'Form',
    'IK',
    'Bisnis Proses',
  ];

  final List<String> _kategoriFormList = const <String>[
    'SOP',
    'Kebijakan',
    'Memo Internal',
    'Form',
    'IK',
    'Bisnis Proses',
  ];

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    final String? role = await AppSession.resolveRole();
    if (mounted) {
      final String r = (role ?? '').trim().toLowerCase();
      setState(() => _isHr = r == 'hr' || r == 'admin' || r == 'super_admin');
    }
    unawaited(_fetchDivisi());
    await _fetch();
  }

  Future<void> _fetchDivisi() async {
    try {
      final String? token = await AppSession.resolveToken();
      final http.Response res = await http
          .get(
            ApiConfig.uri('divisions.php'),
            headers: ApiConfig.authHeaders(token),
          )
          .timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) return;
      final dynamic decoded = jsonDecode(res.body);
      dynamic raw = decoded;
      if (decoded is Map<String, dynamic>) {
        raw = decoded['data'] ?? decoded['divisions'] ?? decoded['result'] ?? decoded['items'];
      }
      if (raw is! List) return;
      final List<_DivisionOption> options = <_DivisionOption>[];
      final Set<int> seenIds = <int>{};
      for (final dynamic item in raw) {
        if (item is! Map) continue;
        final Map<String, dynamic> m = Map<String, dynamic>.from(item);
        final int id = int.tryParse((m['id'] ?? m['division_id'] ?? '').toString().trim()) ?? 0;
        final String name = (m['name'] ?? m['nama'] ?? m['division'] ?? m['divisi'] ?? m['division_name'] ?? '')
            .toString()
            .trim();
        if (id > 0 && name.isNotEmpty && seenIds.add(id)) {
          options.add(_DivisionOption(id: id, name: name));
        }
      }
      if (!mounted) return;
      setState(() {
        _divisiOptions = options;
        _syncDivisiList(_documents);
      });
    } catch (_) {}
  }

  void _syncDivisiList(List<Map<String, dynamic>> docs) {
    final Set<String> names = <String>{'Semua Divisi'};
    for (final _DivisionOption option in _divisiOptions) {
      if (option.name.isNotEmpty) names.add(option.name);
    }
    for (final Map<String, dynamic> doc in docs) {
      final String name = (doc['division_name'] ?? doc['divisi'] ?? doc['division'] ?? '').toString().trim();
      if (name.isNotEmpty) names.add(name);
    }
    _divisiList = names.toList();
    if (!_divisiList.contains(_divisiFilter)) _divisiFilter = 'Semua Divisi';
  }

  Future<void> _fetch() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final String? token = await AppSession.resolveToken();
      final Map<String, String> params = <String, String>{};
      if (_divisiFilter != 'Semua Divisi') params['divisi'] = _divisiFilter;
      if (_kategoriFilter != 'Semua') {
        params['kategori'] = _kategoriFilter;
        params['category'] = _kategoriFilter;
      }
      final http.Response response = await http
          .get(
            ApiConfig.uri('company_regulations.php').replace(queryParameters: params.isEmpty ? null : params),
            headers: ApiConfig.authHeaders(token),
          )
          .timeout(const Duration(seconds: 20));
      if (!mounted) return;
      if (response.statusCode != 200) {
        setState(() {
          _error = 'Gagal memuat regulasi';
          _isLoading = false;
        });
        return;
      }
      final dynamic decoded = jsonDecode(response.body);
      dynamic raw = decoded;
      if (decoded is Map<String, dynamic>) {
        raw = decoded['data'] ?? decoded['documents'] ?? decoded['result'];
      }
      final List<Map<String, dynamic>> docs = <Map<String, dynamic>>[];
      if (raw is List) {
        for (final dynamic item in raw) {
          if (item is Map) {
            docs.add(Map<String, dynamic>.from(item));
          }
        }
      }
      setState(() {
        _documents = docs;
        _syncDivisiList(docs);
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

  List<Map<String, dynamic>> get _filteredDocuments {
    final String q = _search.trim().toLowerCase();
    if (q.isEmpty) return _documents;
    return _documents.where((Map<String, dynamic> doc) {
      final String nomor = (doc['document_number'] ?? doc['nomor'] ?? '').toString().toLowerCase();
      final String judul = (doc['judul'] ?? doc['title'] ?? '').toString().toLowerCase();
      final String deskripsi = (doc['deskripsi'] ?? doc['description'] ?? '').toString().toLowerCase();
      final String divisi = (doc['division_name'] ?? doc['divisi'] ?? '').toString().toLowerCase();
      final String kategori = (doc['kategori'] ?? doc['category'] ?? '').toString().toLowerCase();
      return nomor.contains(q) || judul.contains(q) || deskripsi.contains(q) || divisi.contains(q) || kategori.contains(q);
    }).toList();
  }

  InputDecoration _fieldDecoration(String label, {String? hint, Widget? prefixIcon}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: prefixIcon,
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
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      isDense: true,
    );
  }

  Future<void> _submitRegulation({
    required String action,
    int? id,
    required String nomor,
    required String judul,
    required String divisi,
    int? divisionId,
    required String kategori,
    required String deskripsi,
    List<PlatformFile> lampiran = const <PlatformFile>[],
  }) async {
    final String? token = await AppSession.resolveToken();
    final http.MultipartRequest request = http.MultipartRequest(
      'POST',
      ApiConfig.uri('company_regulations.php'),
    );
    request.headers.addAll(ApiConfig.authHeadersMultipart(token));
    request.fields['action'] = action == 'add' ? 'create' : action;
    if (id != null) request.fields['id'] = id.toString();
    request.fields['nomor'] = nomor;
    request.fields['document_number'] = nomor;
    request.fields['judul'] = judul;
    request.fields['title'] = judul;
    request.fields['divisi'] = divisi;
    request.fields['division'] = divisi;
    if (divisionId != null && divisionId > 0) {
      request.fields['division_id'] = divisionId.toString();
    }
    request.fields['kategori'] = kategori;
    request.fields['category'] = kategori;
    request.fields['deskripsi'] = deskripsi;
    request.fields['description'] = deskripsi;
    for (final PlatformFile file in lampiran) {
      await EmployeeRequest.attachPlatformFile(
        request,
        file,
        fieldNames: const <String>['attachment[]'],
      );
    }
    if (lampiran.isNotEmpty) {
      request.fields['attachment_name'] = lampiran.map((PlatformFile f) => f.name).join(', ');
    }
    final http.StreamedResponse streamed = await request.send().timeout(const Duration(seconds: 120));
    final http.Response response = await http.Response.fromStream(streamed);
    dynamic decoded;
    try {
      decoded = jsonDecode(response.body);
    } catch (_) {
      decoded = null;
    }
    final bool ok = EmployeeRequest.multipartSucceeded(response.statusCode, decoded);
    if (!ok) {
      throw Exception(
        EmployeeRequest.responseMessage(decoded, 'Gagal menyimpan dokumen (HTTP ${response.statusCode})'),
      );
    }
  }
  Future<void> _showRegulationDialog({Map<String, dynamic>? doc}) async {
    final bool isEdit = doc != null;
    final TextEditingController nomorController = TextEditingController(
      text: (doc?['nomor'] ?? doc?['document_number'] ?? '').toString(),
    );
    final TextEditingController judulController = TextEditingController(
      text: (doc?['judul'] ?? doc?['title'] ?? '').toString(),
    );
    final TextEditingController deskripsiController = TextEditingController(
      text: (doc?['deskripsi'] ?? doc?['description'] ?? '').toString(),
    );
    final String existingDivisi =
        (doc?['division_name'] ?? doc?['divisi'] ?? doc?['division'] ?? '').toString().trim();
    final String existingKategori = (doc?['kategori'] ?? doc?['category'] ?? 'SOP').toString().trim();
    _DivisionOption? matchedDivision;
    for (final _DivisionOption option in _divisiOptions) {
      if (existingDivisi.isNotEmpty && option.name.toLowerCase() == existingDivisi.toLowerCase()) {
        matchedDivision = option;
        break;
      }
    }
    int? selectedDivisionId = matchedDivision?.id;
    final TextEditingController divisiController = TextEditingController(
      text: matchedDivision == null ? existingDivisi : '',
    );

    String resolvedDivisi() {
      if (_divisiOptions.isEmpty) return divisiController.text.trim();
      for (final _DivisionOption option in _divisiOptions) {
        if (option.id == selectedDivisionId) return option.name;
      }
      return '';
    }

    String selectedKategori = _kategoriFormList.contains(existingKategori) ? existingKategori : 'SOP';
    List<PlatformFile> selectedFiles = <PlatformFile>[];
    final String existingLampiran =
        (doc?['attachment'] ?? doc?['lampiran'] ?? doc?['file'] ?? doc?['attachment_name'] ?? '').toString().trim();

    final bool? ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext sheetContext) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setSheetState) {
            final double bottomInset = MediaQuery.of(context).viewInsets.bottom;
            return Padding(
              padding: EdgeInsets.only(bottom: bottomInset),
              child: Container(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.92,
                ),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    const SizedBox(height: 10),
                    Container(width: 42, height: 4, decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(99))),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 12, 0),
                      child: Row(
                        children: <Widget>[
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(color: AppColors.field, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.border)),
                            child: const Icon(Icons.description_outlined, color: AppColors.primary),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  isEdit ? 'Edit Dokumen Regulasi' : 'Tambah Dokumen Regulasi',
                                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.textPrimary, letterSpacing: -0.2),
                                ),
                                const SizedBox(height: 2),
                                const Text(
                                  'Lengkapi informasi dokumen dengan jelas dan resmi.',
                                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.pop(sheetContext, false),
                            icon: const Icon(Icons.close_rounded),
                            tooltip: 'Tutup',
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Divider(height: 1, color: AppColors.border),
                    Flexible(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            _sectionLabel('Identitas Dokumen'),
                            const SizedBox(height: 12),
                            TextField(
                              controller: nomorController,
                              keyboardType: TextInputType.number,
                              inputFormatters: <TextInputFormatter>[FilteringTextInputFormatter.digitsOnly],
                              decoration: _fieldDecoration('Nomor Dokumen', hint: 'Contoh: 001', prefixIcon: const Icon(Icons.numbers_rounded, size: 20)),
                            ),
                            const SizedBox(height: 14),
                            TextField(
                              controller: judulController,
                              textCapitalization: TextCapitalization.sentences,
                              decoration: _fieldDecoration('Judul Regulasi', hint: 'Masukkan judul dokumen resmi', prefixIcon: const Icon(Icons.title_rounded, size: 20)),
                            ),
                            const SizedBox(height: 20),
                            _sectionLabel('Klasifikasi'),
                            const SizedBox(height: 12),
                            if (_divisiOptions.isEmpty)
                              TextField(
                                controller: divisiController,
                                decoration: _fieldDecoration('Divisi', hint: 'Ketik nama divisi', prefixIcon: const Icon(Icons.apartment_outlined, size: 20)),
                              )
                            else
                              DropdownButtonFormField<int>(
                                // ignore: deprecated_member_use
                                value: selectedDivisionId,
                                isExpanded: true,
                                icon: const Icon(Icons.keyboard_arrow_down_rounded),
                                decoration: _fieldDecoration('Divisi', hint: 'Pilih divisi', prefixIcon: const Icon(Icons.apartment_outlined, size: 20)),
                                items: _divisiOptions
                                    .map(
                                      (_DivisionOption option) => DropdownMenuItem<int>(
                                        value: option.id,
                                        child: Text(option.name, overflow: TextOverflow.ellipsis),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (int? v) => setSheetState(() => selectedDivisionId = v),
                              ),
                            const SizedBox(height: 14),
                            DropdownButtonFormField<String>(
                              // ignore: deprecated_member_use
                              value: selectedKategori,
                              isExpanded: true,
                              icon: const Icon(Icons.keyboard_arrow_down_rounded),
                              decoration: _fieldDecoration('Kategori', prefixIcon: const Icon(Icons.bookmark_outline_rounded, size: 20)),
                              items: _kategoriFormList
                                  .map((String k) => DropdownMenuItem<String>(value: k, child: Text(k)))
                                  .toList(),
                              onChanged: (String? v) {
                                if (v == null) return;
                                setSheetState(() => selectedKategori = v);
                              },
                            ),
                            const SizedBox(height: 20),
                            _sectionLabel('Isi & Lampiran'),
                            const SizedBox(height: 12),
                            TextField(
                              controller: deskripsiController,
                              minLines: 5,
                              maxLines: 10,
                              textCapitalization: TextCapitalization.sentences,
                              decoration: _fieldDecoration(
                                'Deskripsi / Isi Regulasi',
                                hint: 'Tulis ringkasan atau isi dokumen regulasi...',
                              ),
                            ),
                            const SizedBox(height: 16),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: AppColors.field,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  const Row(
                                    children: <Widget>[
                                      Icon(Icons.attach_file_rounded, size: 18, color: AppColors.textPrimary),
                                      SizedBox(width: 8),
                                      Expanded(
                                        child: Text('Lampiran Dokumen', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  const Text(
                                    'Lampirkan dokumen pendukung. Anda dapat menambahkan lebih dari satu file.',
                                    style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary, height: 1.45),
                                  ),
                                  const SizedBox(height: 12),
                                  LampiranPicker(
                                    label: '',
                                    hint: '',
                                    onChanged: (List<PlatformFile> files) => setSheetState(() => selectedFiles = files),
                                  ),
                                  if (existingLampiran.isNotEmpty) ...<Widget>[
                                    const SizedBox(height: 10),
                                    Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: AppColors.border)),
                                      child: Row(
                                        children: <Widget>[
                                          const Icon(Icons.insert_drive_file_outlined, size: 16, color: AppColors.textSecondary),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              'Lampiran saat ini: $existingLampiran',
                                              style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Divider(height: 1, color: AppColors.border),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => Navigator.pop(sheetContext, false),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size.fromHeight(48),
                                foregroundColor: AppColors.textPrimary,
                                side: const BorderSide(color: AppColors.border),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              ),
                              child: const Text('Batal'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: () {
                                if (judulController.text.trim().isEmpty) {
                                  AppToast.warning('Judul dokumen wajib diisi.');
                                  return;
                                }
                                if (resolvedDivisi().isEmpty) {
                                  AppToast.warning('Pilih divisi terlebih dahulu.');
                                  return;
                                }
                                Navigator.pop(sheetContext, true);
                              },
                              icon: const Icon(Icons.save_outlined, size: 18),
                              style: FilledButton.styleFrom(
                                minimumSize: const Size.fromHeight(48),
                                backgroundColor: AppColors.textPrimary,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              ),
                              label: const Text('Simpan Dokumen'),
                            ),
                          ),
                        ],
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
    divisiController.dispose();
    if (ok != true) return;
    try {
      await _submitRegulation(
        action: isEdit ? 'update' : 'add',
        id: isEdit ? int.tryParse((doc['id'] ?? '').toString()) : null,
        nomor: nomorController.text.trim(),
        judul: judulController.text.trim(),
        divisi: resolvedDivisi(),
        divisionId: selectedDivisionId,
        kategori: selectedKategori.trim(),
        deskripsi: deskripsiController.text.trim(),
        lampiran: selectedFiles,
      );
      if (!mounted) return;
      setState(() {
        _divisiFilter = 'Semua Divisi';
        _kategoriFilter = 'Semua';
        _search = '';
        _searchController.clear();
      });
      AppToast.success(isEdit ? 'Dokumen regulasi berhasil diperbarui.' : 'Dokumen regulasi berhasil ditambahkan.');
      await _fetch();
    } catch (e) {
      if (!mounted) return;
      final String msg = e.toString().replaceFirst('Exception: ', '').trim();
      AppToast.error(msg.isEmpty ? 'Gagal menyimpan dokumen regulasi.' : msg);
    }
  }

  Widget _sectionLabel(String text) {
    return Text(
      text.toUpperCase(),
      style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 1.2, color: AppColors.textSecondary),
    );
  }

  Future<void> _hapus(Map<String, dynamic> doc) async {
    final int id = int.tryParse((doc['id'] ?? '').toString()) ?? 0;
    if (id <= 0) return;
    final bool? yakin = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (BuildContext context) => Container(
        margin: const EdgeInsets.all(16),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(24)),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(width: 42, height: 4, margin: const EdgeInsets.only(bottom: 16), decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(99))),
              const Text('Hapus Dokumen Regulasi?', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
              const SizedBox(height: 8),
              const Text('Dokumen yang dihapus tidak dapat dikembalikan. Pastikan dokumen ini memang sudah tidak diperlukan.', style: TextStyle(fontSize: 13, height: 1.5, color: AppColors.textSecondary)),
              const SizedBox(height: 18),
              Row(
                children: <Widget>[
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context, false),
                      style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                      child: const Text('Batal'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      style: FilledButton.styleFrom(backgroundColor: AppColors.danger, minimumSize: const Size.fromHeight(46), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                      child: const Text('Hapus'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (yakin != true) return;
    try {
      final String? token = await AppSession.resolveToken();
      final http.Response res = await http
          .post(
            ApiConfig.uri('company_regulations.php'),
            headers: ApiConfig.authHeaders(token),
            body: jsonEncode(<String, dynamic>{'action': 'delete', 'id': id}),
          )
          .timeout(const Duration(seconds: 20));
      if (res.statusCode >= 200 && res.statusCode < 300) {
        AppToast.success('Dokumen berhasil dihapus.');
      } else {
        AppToast.error('Gagal menghapus dokumen (HTTP ${res.statusCode}).');
      }
      await _fetch();
    } catch (_) {
      if (!mounted) return;
      AppToast.error('Gagal menghapus dokumen regulasi.');
    }
  }

  Future<void> _tambah() => _showRegulationDialog();
  Future<void> _edit(Map<String, dynamic> doc) => _showRegulationDialog(doc: doc);

  void _bukaDetail(Map<String, dynamic> doc) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => DetailCompanyRegulationScreen(doc: doc)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final List<Map<String, dynamic>> docs = _filteredDocuments;
    final bool adaFilterAktif = _divisiFilter != 'Semua Divisi' || _kategoriFilter != 'Semua' || _search.trim().isNotEmpty;

    return Scaffold(
      appBar: const GlassAppBar(title: Text('Regulasi Perusahaan')),
      floatingActionButton: _isHr
          ? FloatingActionButton.extended(
              onPressed: _tambah,
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_rounded),
              label: const Text(
                'Tambah Regulasi',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            )
          : null,
      body: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final double hPad = constraints.maxWidth < 420 ? 14 : 20;
            return AppRefreshIndicator(
              onRefresh: _fetch,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(hPad, 8, hPad, 120),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 980),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        _buildHero(adaFilterAktif: adaFilterAktif, jumlah: docs.length),
                        const SizedBox(height: 16),
                        _buildFilterPanel(),
                        const SizedBox(height: 18),
                        Row(
                          children: <Widget>[
                            const Expanded(
                              child: Text(
                                'Arsip Dokumen',
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                            if (!_isLoading && _error == null)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.primary.withValues(alpha: 0.10),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  '${docs.length} dokumen',
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        _buildList(docs),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildHero({required bool adaFilterAktif, required int jumlah}) {
    final bool compact = MediaQuery.sizeOf(context).width < 420;
    final String diperbarui =
        DateFormat('d MMM yyyy', 'id_ID').format(DateTime.now());
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(compact ? 16 : 20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: <Color>[Color(0xFF6C4DFF), Color(0xFF3B82F6)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.25),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        children: <Widget>[
          Positioned(
            right: -16,
            top: -20,
            child: Icon(
              Icons.gavel_rounded,
              size: 112,
              color: Colors.white.withValues(alpha: 0.12),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.25),
                      ),
                    ),
                    child: const Icon(
                      Icons.menu_book_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Regulasi Perusahaan',
                          style: TextStyle(
                            fontSize: compact ? 17 : 19,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                            letterSpacing: -0.3,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Arsip resmi SOP, kebijakan, dan memo internal.',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: Colors.white.withValues(alpha: 0.84),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: <Widget>[
                  _heroStat('$jumlah', 'Dokumen'),
                  _heroDivider(),
                  _heroStat(adaFilterAktif ? 'Aktif' : 'Semua', 'Filter'),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: Icon(
                      Icons.update_rounded,
                      size: 12,
                      color: Colors.white.withValues(alpha: 0.78),
                    ),
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      'Diperbarui $diperbarui',
                      style: TextStyle(
                        fontSize: 10,
                        height: 1.35,
                        color: Colors.white.withValues(alpha: 0.78),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _heroStat(String value, String label) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w900,
              color: Colors.white,
              height: 1,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              color: Colors.white.withValues(alpha: 0.78),
            ),
          ),
        ],
      ),
    );
  }

  Widget _heroDivider() {
    return Container(
      width: 1,
      height: 28,
      margin: const EdgeInsets.symmetric(horizontal: 12),
      color: Colors.white.withValues(alpha: 0.25),
    );
  }

  Widget _buildFilterPanel() {
    final bool adaFilter = _divisiFilter != 'Semua Divisi' || _kategoriFilter != 'Semua' || _search.trim().isNotEmpty;
    final bool compact = MediaQuery.sizeOf(context).width < 420;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: const Icon(
                  Icons.tune_rounded,
                  size: 16,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Pencarian & Filter',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              if (adaFilter)
                TextButton.icon(
                  onPressed: () {
                    setState(() {
                      _divisiFilter = 'Semua Divisi';
                      _kategoriFilter = 'Semua';
                      _search = '';
                      _searchController.clear();
                    });
                    _fetch();
                  },
                  icon: const Icon(Icons.restart_alt_rounded, size: 16),
                  label: Text(compact ? 'Reset' : 'Reset Filter'),
                  style: TextButton.styleFrom(foregroundColor: AppColors.primary, visualDensity: VisualDensity.compact),
                ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _searchController,
            onChanged: (String value) => setState(() => _search = value),
            decoration: _fieldDecoration(
              'Cari Dokumen',
              hint: 'Cari nomor, judul, kategori, atau isi...',
              prefixIcon: const Icon(Icons.search_rounded),
            ),
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final bool stacked = constraints.maxWidth < 640;
              final Widget divisi = DropdownButtonFormField<String>(
                // ignore: deprecated_member_use
                value: _divisiFilter,
                isExpanded: true,
                icon: const Icon(Icons.keyboard_arrow_down_rounded),
                decoration: _fieldDecoration('Divisi'),
                items: _divisiList
                    .map((String v) => DropdownMenuItem<String>(value: v, child: Text(v, overflow: TextOverflow.ellipsis)))
                    .toList(),
                onChanged: (String? v) {
                  if (v == null) return;
                  setState(() => _divisiFilter = v);
                  _fetch();
                },
              );
              final Widget kategori = DropdownButtonFormField<String>(
                // ignore: deprecated_member_use
                value: _kategoriFilter,
                isExpanded: true,
                icon: const Icon(Icons.keyboard_arrow_down_rounded),
                decoration: _fieldDecoration('Kategori'),
                items: _kategoriList
                    .map((String v) => DropdownMenuItem<String>(value: v, child: Text(v, overflow: TextOverflow.ellipsis)))
                    .toList(),
                onChanged: (String? v) {
                  if (v == null) return;
                  setState(() => _kategoriFilter = v);
                  _fetch();
                },
              );
              if (stacked) {
                return Column(children: <Widget>[divisi, const SizedBox(height: 12), kategori]);
              }
              return Row(children: <Widget>[Expanded(child: divisi), const SizedBox(width: 12), Expanded(child: kategori)]);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildList(List<Map<String, dynamic>> docs) {
    if (_isLoading) {
      return Column(
        children: <Widget>[
          for (int i = 0; i < 3; i++)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.border)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Container(width: 110, height: 10, decoration: BoxDecoration(color: AppColors.border.withValues(alpha: 0.6), borderRadius: BorderRadius.circular(6))),
                  const SizedBox(height: 14),
                  Container(width: double.infinity, height: 16, decoration: BoxDecoration(color: AppColors.border.withValues(alpha: 0.5), borderRadius: BorderRadius.circular(6))),
                  const SizedBox(height: 10),
                  Container(width: double.infinity, height: 10, decoration: BoxDecoration(color: AppColors.border.withValues(alpha: 0.35), borderRadius: BorderRadius.circular(6))),
                  const SizedBox(height: 8),
                  Container(width: 180, height: 10, decoration: BoxDecoration(color: AppColors.border.withValues(alpha: 0.35), borderRadius: BorderRadius.circular(6))),
                ],
              ),
            ),
        ],
      );
    }

    if (_error != null) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.border)),
        child: Column(
          children: <Widget>[
            const Icon(Icons.cloud_off_rounded, size: 34, color: AppColors.textSecondary),
            const SizedBox(height: 10),
            Text(_error!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
            const SizedBox(height: 12),
            OutlinedButton.icon(onPressed: _fetch, icon: const Icon(Icons.refresh_rounded, size: 18), label: const Text('Coba lagi')),
          ],
        ),
      );
    }

    if (docs.isEmpty) {
      final bool adaFilter = _divisiFilter != 'Semua Divisi' || _kategoriFilter != 'Semua' || _search.trim().isNotEmpty;
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 20),
        decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.border)),
        child: Column(
          children: <Widget>[
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(color: AppColors.field, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.border)),
              child: const Icon(Icons.folder_open_outlined, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 14),
            Text(
              adaFilter ? 'Tidak ada dokumen yang sesuai' : 'Belum ada dokumen regulasi',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
            ),
            const SizedBox(height: 6),
            Text(
              adaFilter ? 'Coba ubah kata kunci atau filter yang dipilih.' : 'Dokumen regulasi yang tersedia akan tampil di sini.',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary, height: 1.5),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: docs.length,
      itemBuilder: (BuildContext context, int index) {
        final Map<String, dynamic> doc = docs[index];
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: CompanyRegulationCard(
            doc: doc,
            featured: index == 0,
            isHr: _isHr,
            onTap: () => _bukaDetail(doc),
            onEdit: _isHr ? () => _edit(doc) : null,
            onDelete: _isHr ? () => _hapus(doc) : null,
          ),
        );
      },
    );
  }
}
