import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

import '../config/api_config.dart';
import '../services/app_session.dart';
import '../theme/app_theme.dart';
import '../widgets/glass_app_bar.dart';
import '../widgets/section_card.dart';

class MedicalClaimScreen extends StatefulWidget {
  const MedicalClaimScreen({super.key});

  @override
  State<MedicalClaimScreen> createState() => _MedicalClaimScreenState();
}

class _MedicalClaimScreenState extends State<MedicalClaimScreen> {
  bool _isLoading = true;
  String? _error;
  bool _isHr = false;
  String _statusFilter = 'Semua';
  List<Map<String, dynamic>> _claims = const <Map<String, dynamic>>[];

  final List<String> _statusList = const <String>[
    'Semua',
    'Menunggu',
    'Disetujui',
    'Ditolak',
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
      if (_statusFilter != 'Semua') params['status'] = _statusFilter;
      final http.Response response = await http
          .get(
            ApiConfig.uri('medical_claims.php').replace(
              queryParameters: params.isEmpty ? null : params,
            ),
            headers: ApiConfig.authHeaders(token),
          )
          .timeout(const Duration(seconds: 20));
      if (!mounted) return;
      if (response.statusCode != 200) {
        setState(() {
          _error = 'Gagal memuat medical claim';
          _isLoading = false;
        });
        return;
      }
      final dynamic decoded = jsonDecode(response.body);
      dynamic raw = decoded;
      if (decoded is Map<String, dynamic>) {
        raw = decoded['data'] ?? decoded['claims'] ?? decoded['result'];
      }
      final List<Map<String, dynamic>> items = <Map<String, dynamic>>[];
      if (raw is List) {
        for (final dynamic item in raw) {
          if (item is Map<String, dynamic>) items.add(item);
        }
      }
      setState(() {
        _claims = items;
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

  String _statusLabel(Map<String, dynamic> claim) {
    final String raw = (claim['status'] ?? claim['status_label'] ?? '')
        .toString()
        .trim()
        .toLowerCase();
    if (raw == '2' || raw == 'approved' || raw == 'disetujui') return 'Disetujui';
    if (raw == '3' || raw == 'rejected' || raw == 'ditolak') return 'Ditolak';
    return 'Menunggu';
  }

  Future<void> _ajukan() async {
    final TextEditingController tanggal = TextEditingController(
      text: DateFormat('yyyy-MM-dd').format(DateTime.now()),
    );
    final TextEditingController pasien = TextEditingController();
    final TextEditingController hubungan = TextEditingController();
    final TextEditingController rs = TextEditingController();
    final TextEditingController diagnosa = TextEditingController();
    final TextEditingController nominal = TextEditingController();
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('+ Ajukan Medical Claim'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TextField(controller: tanggal, decoration: const InputDecoration(labelText: 'Tanggal Berobat')),
              TextField(controller: pasien, decoration: const InputDecoration(labelText: 'Nama Pasien')),
              TextField(controller: hubungan, decoration: const InputDecoration(labelText: 'Hubungan Pasien')),
              TextField(controller: rs, decoration: const InputDecoration(labelText: 'Nama RS/Klinik')),
              TextField(controller: diagnosa, decoration: const InputDecoration(labelText: 'Diagnosa')),
              TextField(controller: nominal, decoration: const InputDecoration(labelText: 'Nominal Klaim'), keyboardType: TextInputType.number),
            ],
          ),
        ),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Kirim')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final String? token = await AppSession.resolveToken();
      await http
          .post(
            ApiConfig.uri('medical_claims.php'),
            headers: ApiConfig.authHeaders(token),
            body: jsonEncode(<String, dynamic>{
              'action': 'create',
              'tanggal_berobat': tanggal.text.trim(),
              'nama_pasien': pasien.text.trim(),
              'hubungan_pasien': hubungan.text.trim(),
              'nama_rs': rs.text.trim(),
              'diagnosa': diagnosa.text.trim(),
              'nominal': nominal.text.trim(),
            }),
          )
          .timeout(const Duration(seconds: 20));
      await _fetch();
    } catch (_) {}
  }

  Future<void> _proses(Map<String, dynamic> claim) async {
    final int id = int.tryParse((claim['id'] ?? '').toString()) ?? 0;
    if (id <= 0) return;
    final TextEditingController nominalDisetujui = TextEditingController();
    final TextEditingController catatan = TextEditingController();
    final String? aksi = await showDialog<String>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('Proses Klaim'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TextField(
                controller: nominalDisetujui,
                decoration: const InputDecoration(labelText: 'Nominal Disetujui'),
                keyboardType: TextInputType.number,
              ),
              TextField(
                controller: catatan,
                decoration: const InputDecoration(labelText: 'Catatan HR'),
              ),
            ],
          ),
        ),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.pop(context, 'reject'), child: const Text('Tolak')),
          FilledButton(onPressed: () => Navigator.pop(context, 'approve'), child: const Text('Setujui')),
        ],
      ),
    );
    if (aksi == null) return;
    try {
      final String? token = await AppSession.resolveToken();
      await http
          .post(
            ApiConfig.uri('medical_claims.php'),
            headers: ApiConfig.authHeaders(token),
            body: jsonEncode(<String, dynamic>{
              'action': aksi == 'approve' ? 'approve' : 'reject',
              'id': id,
              'nominal_disetujui': nominalDisetujui.text.trim(),
              'catatan_hr': catatan.text.trim(),
              'alasan': catatan.text.trim(),
            }),
          )
          .timeout(const Duration(seconds: 20));
      await _fetch();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final double totalDiajukan = _claims.fold<double>(
      0,
      (double s, Map<String, dynamic> c) =>
          s + (double.tryParse((c['nominal'] ?? c['nominal_klaim'] ?? '0').toString()) ?? 0),
    );
    final double totalDisetujui = _claims.fold<double>(
      0,
      (double s, Map<String, dynamic> c) =>
          s + (double.tryParse((c['nominal_disetujui'] ?? '0').toString()) ?? 0),
    );

    return Scaffold(
      appBar: const GlassAppBar(title: Text('Medical Claim')),
      floatingActionButton: !_isHr
          ? FloatingActionButton.extended(
              onPressed: _ajukan,
              icon: const Icon(Icons.add),
              label: const Text('+ Ajukan Medical Claim'),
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
                    child: SectionCard(
                      child: Column(
                        children: <Widget>[
                          const Text('Total Diajukan', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                          Text(totalDiajukan.toStringAsFixed(0), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: SectionCard(
                      child: Column(
                        children: <Widget>[
                          const Text('Total Disetujui', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                          Text(totalDisetujui.toStringAsFixed(0), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (_isHr)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: DropdownButtonFormField<String>(
                  initialValue: _statusFilter,
                  items: _statusList
                      .map((String v) =>
                          DropdownMenuItem<String>(value: v, child: Text(v)))
                      .toList(),
                  onChanged: (String? v) {
                    if (v == null) return;
                    setState(() => _statusFilter = v);
                    _fetch();
                  },
                  decoration: const InputDecoration(labelText: 'Filter Status'),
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
                            itemCount: _claims.length,
                            itemBuilder: (BuildContext context, int index) {
                              final Map<String, dynamic> claim = _claims[index];
                              final String status = _statusLabel(claim);
                              return Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                child: SectionCard(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        (claim['nama_pasien'] ?? claim['patient_name'] ?? '').toString(),
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text('Status: $status'),
                                      Text('Diajukan: ${(claim['nominal'] ?? claim['nominal_klaim'] ?? 0).toString()}'),
                                      Text('Disetujui: ${(claim['nominal_disetujui'] ?? 0).toString()}'),
                                      if ((claim['catatan_hr'] ?? claim['catatan'] ?? '').toString().isNotEmpty)
                                        Text('Catatan HR: ${(claim['catatan_hr'] ?? claim['catatan']).toString()}'),
                                      if (_isHr) ...<Widget>[
                                        const SizedBox(height: 8),
                                        OutlinedButton(
                                          onPressed: () => _proses(claim),
                                          child: const Text('Proses Klaim'),
                                        ),
                                      ],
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