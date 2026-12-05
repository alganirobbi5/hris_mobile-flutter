import 'dart:async';
import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

import '../widgets/app_refresh_indicator.dart';
import '../widgets/app_toast.dart';
import '../widgets/company_regulation_card.dart';
import '../widgets/lampiran_preview.dart';

import '../config/api_config.dart';
import '../services/app_session.dart';
import '../services/employee_request.dart';
import '../theme/app_theme.dart';
import '../widgets/glass_app_bar.dart';
import '../widgets/section_card.dart';
import 'detail_company_regulation_screen.dart';

class _DivisionOption {
  const _DivisionOption({required this.id, required this.name});

  final int id;
  final String name;
}

class CompanyRegulationScreen extends StatefulWidget {
  const CompanyRegulationScreen({super.key});

  @override
  State<CompanyRegulationScreen> createState() =>
      _CompanyRegulationScreenState();
}

class _CompanyRegulationScreenState extends State<CompanyRegulationScreen> {
  bool _isLoading = true;
  String? _error;
  bool _isHr = false;
  String _divisiFilter = 'Semua Divisi';
  String _kategoriFilter = 'Semua';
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
        raw = decoded['data'] ??
            decoded['divisions'] ??
            decoded['result'] ??
            decoded['items'];
      }
      if (raw is! List) return;
      final List<_DivisionOption> options = <_DivisionOption>[];
      final Set<int> seenIds = <int>{};
      for (final dynamic item in raw) {
        if (item is! Map) continue;
        final Map<String, dynamic> m = Map<String, dynamic>.from(item);
        final int id = int.tryParse(
              (m['id'] ?? m['division_id'] ?? '').toString().trim(),
            ) ??
            0;
        final String name = (m['name'] ??
                m['nama'] ??
                m['division'] ??
                m['divisi'] ??
                m['division_name'] ??
                '')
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
      final String name = (doc['division_name'] ??
              doc['divisi'] ??
              doc['division'] ??
              '')
          .toString()
          .trim();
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
            ApiConfig.uri('company_regulations.php')
                .replace(queryParameters: params.isEmpty ? null : params),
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

  InputDecoration _fieldDecoration(String label, {String? hint}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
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
    final http.StreamedResponse streamed =
        await request.send().timeout(const Duration(seconds: 120));
    final http.Response response = await http.Response.fromStream(streamed);
    dynamic decoded;
    try {
      decoded = jsonDecode(response.body);
    } catch (_) {
      decoded = null;
    }
    final bool ok = EmployeeRequest.multipartSucceeded(
      response.statusCode,
      decoded,
    );
    if (!ok) {
      throw Exception(
        EmployeeRequest.responseMessage(
          decoded,
          'Gagal menyimpan dokumen (HTTP ${response.statusCode})',
        ),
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
    final String existingDivisi = (doc?['division_name'] ??
            doc?['divisi'] ??
            doc?['division'] ??
            '')
        .toString()
        .trim();
    final String existingKategori =
        (doc?['kategori'] ?? doc?['category'] ?? 'SOP').toString().trim();
    _DivisionOption? matchedDivision;
    for (final _DivisionOption option in _divisiOptions) {
      if (existingDivisi.isNotEmpty &&
          option.name.toLowerCase() == existingDivisi.toLowerCase()) {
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

    String selectedKategori =
        _kategoriFormList.contains(existingKategori) ? existingKategori : 'SOP';
    List<PlatformFile> selectedFiles = <PlatformFile>[];
    final String existingLampiran = (doc?['attachment'] ??
            doc?['lampiran'] ??
            doc?['file'] ??
            doc?['attachment_name'] ??
            '')
        .toString()
        .trim();

    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setDialogState) {
            return AlertDialog(
              insetPadding:
                  const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              title: Text(isEdit ? 'Edit Dokumen Regulasi' : 'Tambah Dokumen Regulasi'),
              content: SizedBox(
                width: MediaQuery.of(context).size.width,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      TextField(
                        controller: nomorController,
                        keyboardType: TextInputType.number,
                        inputFormatters: <TextInputFormatter>[FilteringTextInputFormatter.digitsOnly],
                        decoration: _fieldDecoration('Nomor Dokumen', hint: 'Contoh: 001'),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: judulController,
                        decoration: _fieldDecoration('Judul'),
                      ),
                      const SizedBox(height: 14),
                      if (_divisiOptions.isEmpty)
                        TextField(
                          controller: divisiController,
                          decoration: _fieldDecoration(
                            'Divisi',
                            hint: 'Ketik nama divisi',
                          ),
                        )
                      else
                        DropdownButtonFormField<int>(
                          initialValue: selectedDivisionId,
                          isExpanded: true,
                          decoration: _fieldDecoration('Divisi'),
                          hint: const Text('Pilih divisi'),
                          items: _divisiOptions
                              .map(
                                (_DivisionOption option) =>
                                    DropdownMenuItem<int>(
                                  value: option.id,
                                  child: Text(
                                    option.name,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (int? v) =>
                              setDialogState(() => selectedDivisionId = v),
                        ),
                      const SizedBox(height: 14),
                      DropdownButtonFormField<String>(
                        initialValue: selectedKategori,
                        isExpanded: true,
                        decoration: _fieldDecoration('Kategori'),
                        items: _kategoriFormList
                            .map(
                              (String k) => DropdownMenuItem<String>(
                                value: k,
                                child: Text(k),
                              ),
                            )
                            .toList(),
                        onChanged: (String? v) {
                          if (v == null) return;
                          setDialogState(() => selectedKategori = v);
                        },
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: deskripsiController,
                        maxLines: 3,
                        decoration: _fieldDecoration('Deskripsi'),
                      ),
                      const SizedBox(height: 14),
                      LampiranPicker(
                        label: 'Lampiran Dokumen',
                        hint: 'Bisa tambah lebih dari satu dokumen.',
                        onChanged: (List<PlatformFile> files) =>
                            setDialogState(() => selectedFiles = files),
                      ),
                      if (existingLampiran.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            'Lampiran saat ini: $existingLampiran',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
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
                  onPressed: () {
                    if (judulController.text.trim().isEmpty) {
                      AppToast.warning('Judul dokumen wajib diisi.');
                      return;
                    }
                    if (resolvedDivisi().isEmpty) {
                      AppToast.warning('Pilih divisi terlebih dahulu.');
                      return;
                    }
                    Navigator.pop(dialogContext, true);
                  },
                  child: const Text('Simpan'),
                ),
              ],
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
      await _fetch();
    } catch (e) {
      if (!mounted) return;
      final String msg = e.toString().replaceFirst('Exception: ', '').trim();
      AppToast.error(msg.isEmpty ? 'Gagal menyimpan dokumen regulasi.' : msg);
    }
  }

  Future<void> _hapus(Map<String, dynamic> doc) async {
    final int id = int.tryParse((doc['id'] ?? '').toString()) ?? 0;
    if (id <= 0) return;
    final bool? yakin = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('Hapus Dokumen?'),
        content: const Text('Dokumen regulasi ini akan dihapus.'),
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
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gagal menghapus dokumen regulasi.')),
      );
    }
  }

  Future<void> _tambah() => _showRegulationDialog();
  Future<void> _edit(Map<String, dynamic> doc) =>
      _showRegulationDialog(doc: doc);

  void _bukaDetail(Map<String, dynamic> doc) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => DetailCompanyRegulationScreen(doc: doc),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const GlassAppBar(title: Text('Company Regulation')),
      floatingActionButton: _isHr
          ? Padding(
              padding: const EdgeInsets.only(bottom: 84),
              child: FloatingActionButton(
                onPressed: _tambah,
                tooltip: 'Tambah dokumen regulasi',
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                child: const Icon(Icons.add),
              ),
            )
          : null,
      body: SafeArea(
        top: false,
        child: AppRefreshIndicator(
          onRefresh: _fetch,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  DateFormat('EEEE, d MMMM yyyy', 'id_ID').format(DateTime.now()),
                  style: const TextStyle(
                    fontSize: 9.5,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                const Divider(height: 1, thickness: 2, color: AppColors.textPrimary),
                const SizedBox(height: 14),
                const Text(
                  'Company Regulation',
                  style: TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.8,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Container(width: 48, height: 3, color: AppColors.textPrimary),
                const SizedBox(height: 20),
                SectionCard(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: _divisiFilter,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Divisi',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          items: _divisiList
                              .map(
                                (String v) => DropdownMenuItem<String>(
                                  value: v,
                                  child: Text(v, overflow: TextOverflow.ellipsis),
                                ),
                              )
                              .toList(),
                          onChanged: (String? v) {
                            if (v == null) return;
                            setState(() => _divisiFilter = v);
                            _fetch();
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: _kategoriFilter,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Kategori',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          items: _kategoriList
                              .map(
                                (String v) => DropdownMenuItem<String>(
                                  value: v,
                                  child: Text(v, overflow: TextOverflow.ellipsis),
                                ),
                              )
                              .toList(),
                          onChanged: (String? v) {
                            if (v == null) return;
                            setState(() => _kategoriFilter = v);
                            _fetch();
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: <Widget>[
                    Container(width: 4, height: 16, color: AppColors.textPrimary),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'DOKUMEN REGULASI',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.2,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    if (!_isLoading && _error == null)
                      Text(
                        '${_documents.length} data',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                _buildList(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildList() {
    if (_isLoading) {
      return Column(
        children: <Widget>[
          for (int i = 0; i < 3; i++)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Container(
                    width: 90,
                    height: 12,
                    decoration: BoxDecoration(
                      color: AppColors.border.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    height: 16,
                    decoration: BoxDecoration(
                      color: AppColors.border.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    height: 10,
                    decoration: BoxDecoration(
                      color: AppColors.border.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                ],
              ),
            ),
        ],
      );
    }

    if (_error != null) {
      return SectionCard(
        child: Column(
          children: <Widget>[
            const Icon(
              Icons.cloud_off_rounded,
              size: 32,
              color: AppColors.textSecondary,
            ),
            const SizedBox(height: 10),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 12),
            TextButton.icon(
              onPressed: _fetch,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Coba lagi'),
            ),
          ],
        ),
      );
    }

    if (_documents.isEmpty) {
      return const SectionCard(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 28),
          child: Center(
            child: Text(
              'Belum ada dokumen regulasi',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
          ),
        ),
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _documents.length,
      itemBuilder: (BuildContext context, int index) {
        final Map<String, dynamic> doc = _documents[index];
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
