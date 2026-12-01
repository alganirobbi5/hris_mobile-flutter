import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import '../services/app_session.dart';
import '../theme/app_theme.dart';
import '../widgets/glass_app_bar.dart';
import '../widgets/section_card.dart';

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
  List<String> _divisiList = const <String>['Semua Divisi'];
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

  @override
  void initState() {
    super.initState();
    _loadRole();
    _fetch();
  }

  Future<void> _loadRole() async {
    final String? role = await AppSession.resolveRole();
    if (!mounted) return;
    setState(() => _isHr = AppSession.isHrRole(role));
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
      if (_kategoriFilter != 'Semua') params['kategori'] = _kategoriFilter;
      final http.Response response = await http
          .get(
            ApiConfig.uri('company_regulations.php').replace(
              queryParameters: params.isEmpty ? null : params,
            ),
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
      final Set<String> divisiSet = <String>{'Semua Divisi'};
      if (raw is List) {
        for (final dynamic item in raw) {
          if (item is Map<String, dynamic>) {
            docs.add(item);
            final String d = (item['divisi'] ?? item['division'] ?? '').toString();
            if (d.trim().isNotEmpty) divisiSet.add(d.trim());
          }
        }
      }
      setState(() {
        _documents = docs;
        _divisiList = divisiSet.toList();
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

  Future<void> _hapus(Map<String, dynamic> doc) async {
    final int id = int.tryParse((doc['id'] ?? '').toString()) ?? 0;
    if (id <= 0) return;
    try {
      final String? token = await AppSession.resolveToken();
      await http
          .post(
            ApiConfig.uri('company_regulations.php'),
            headers: ApiConfig.authHeaders(token),
            body: jsonEncode(<String, dynamic>{'action': 'delete', 'id': id}),
          )
          .timeout(const Duration(seconds: 20));
      await _fetch();
    } catch (_) {}
  }

  Future<void> _tambah() async {
    final TextEditingController nomor = TextEditingController();
    final TextEditingController judul = TextEditingController();
    final TextEditingController divisi = TextEditingController();
    final TextEditingController kategori = TextEditingController(text: 'SOP');
    final TextEditingController deskripsi = TextEditingController();
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('Tambah Dokumen Regulasi'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TextField(controller: nomor, decoration: const InputDecoration(labelText: 'Nomor Dokumen')),
              TextField(controller: judul, decoration: const InputDecoration(labelText: 'Judul')),
              TextField(controller: divisi, decoration: const InputDecoration(labelText: 'Divisi')),
              TextField(controller: kategori, decoration: const InputDecoration(labelText: 'Kategori')),
              TextField(controller: deskripsi, decoration: const InputDecoration(labelText: 'Deskripsi')),
            ],
          ),
        ),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Simpan')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final String? token = await AppSession.resolveToken();
      await http
          .post(
            ApiConfig.uri('company_regulations.php'),
            headers: ApiConfig.authHeaders(token),
            body: jsonEncode(<String, dynamic>{
              'action': 'add',
              'nomor': nomor.text.trim(),
              'judul': judul.text.trim(),
              'divisi': divisi.text.trim(),
              'kategori': kategori.text.trim(),
              'deskripsi': deskripsi.text.trim(),
            }),
          )
          .timeout(const Duration(seconds: 20));
      await _fetch();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const GlassAppBar(title: Text('Company Regulation')),
      floatingActionButton: _isHr
          ? FloatingActionButton.extended(
              onPressed: _tambah,
              icon: const Icon(Icons.add),
              label: const Text('+ Tambah Dokumen Regulasi'),
            )
          : null,
      body: SafeArea(
        top: false,
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _divisiFilter,
                      items: _divisiList
                          .map((String v) =>
                              DropdownMenuItem<String>(value: v, child: Text(v)))
                          .toList(),
                      onChanged: (String? v) {
                        if (v == null) return;
                        setState(() => _divisiFilter = v);
                        _fetch();
                      },
                      decoration: const InputDecoration(labelText: 'Divisi'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _kategoriFilter,
                      items: _kategoriList
                          .map((String v) =>
                              DropdownMenuItem<String>(value: v, child: Text(v)))
                          .toList(),
                      onChanged: (String? v) {
                        if (v == null) return;
                        setState(() => _kategoriFilter = v);
                        _fetch();
                      },
                      decoration: const InputDecoration(labelText: 'Kategori'),
                    ),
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
                            itemCount: _documents.length,
                            itemBuilder: (BuildContext context, int index) {
                              final Map<String, dynamic> doc = _documents[index];
                              return Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                child: SectionCard(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        (doc['nomor'] ?? doc['nomor_dokumen'] ?? '').toString(),
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        (doc['judul'] ?? doc['title'] ?? '').toString(),
                                        style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Divisi: ${(doc['divisi'] ?? doc['division'] ?? 'Semua Divisi').toString()}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        (doc['deskripsi'] ?? doc['description'] ?? '').toString(),
                                        style: const TextStyle(fontSize: 12),
                                      ),
                                      const SizedBox(height: 8),
                                      Row(
                                        children: <Widget>[
                                          OutlinedButton.icon(
                                            onPressed: () {},
                                            icon: const Icon(Icons.open_in_new_rounded, size: 16),
                                            label: const Text('Buka/Unduh'),
                                          ),
                                          if (_isHr) ...<Widget>[
                                            const SizedBox(width: 8),
                                            IconButton(
                                              icon: const Icon(Icons.delete_outline_rounded,
                                                  color: AppColors.danger),
                                              onPressed: () => _hapus(doc),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ],
                                  ),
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