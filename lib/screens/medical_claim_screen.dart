import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

import '../config/api_config.dart';
import '../services/app_session.dart';
import '../theme/app_theme.dart';
import '../widgets/glass_app_bar.dart';
import '../widgets/section_card.dart';
import '../widgets/app_toast.dart';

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

  // File picker state
  List<PlatformFile> _selectedFiles = [];
  bool _isPickingFile = false;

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

  bool _isImageFile(String? extension) {
    if (extension == null) return false;
    final String lower = extension.toLowerCase();
    return lower.startsWith('image/') || lower == 'png' || lower == 'jpg' || lower == 'jpeg' || lower == 'webp';
  }

  Future<void> _pickFiles() async {
    if (_isPickingFile) return;
    setState(() => _isPickingFile = true);
    try {
      final FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: <String>['jpg', 'jpeg', 'png', 'webp', 'pdf', 'doc', 'docx'],
        allowMultiple: true,
      );
      if (result != null) {
        setState(() => _selectedFiles = result.files.where((f) => f.name.isNotEmpty).toList());
      }
    } catch (_) {
      if (!mounted) return;
      AppToast.show('Gagal memilih file', type: AppToast.typeFromMessage('Gagal memilih file'));
    } finally {
      if (mounted) setState(() => _isPickingFile = false);
    }
  }

  void _removeFile(PlatformFile file) {
    setState(() => _selectedFiles.remove(file));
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

    void showError(String message) {
      if (!mounted) return;
      AppToast.show(message, type: AppToast.typeFromMessage(message));
    }

    final bool? ok = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (BuildContext context) => AlertDialog(
        title: Text('+ Ajukan Medical Claim'),
        content: SingleChildScrollView(
          padding: EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              SizedBox(height: 8),
              TextField(
                controller: tanggal,
                decoration: InputDecoration(
                  labelText: 'Tanggal Berobat',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Color(0xFFB0B0B0), width: 1),
                  ),
                  contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                ),
              ),
              SizedBox(height: 14),
              TextField(
                controller: pasien,
                decoration: InputDecoration(
                  labelText: 'Nama Pasien',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Color(0xFFB0B0B0), width: 1),
                  ),
                  contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                ),
              ),
              SizedBox(height: 14),
              TextField(
                controller: hubungan,
                decoration: InputDecoration(
                  labelText: 'Hubungan Pasien',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Color(0xFFB0B0B0), width: 1),
                  ),
                  contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                ),
              ),
              SizedBox(height: 14),
              TextField(
                controller: rs,
                decoration: InputDecoration(
                  labelText: 'Nama RS/Klinik',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Color(0xFFB0B0B0), width: 1),
                  ),
                  contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                ),
              ),
              SizedBox(height: 14),
              TextField(
                controller: diagnosa,
                decoration: InputDecoration(
                  labelText: 'Diagnosa',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Color(0xFFB0B0B0), width: 1),
                  ),
                  contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                ),
              ),
              SizedBox(height: 14),
              TextField(
                controller: nominal,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Nominal Klaim',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Color(0xFFB0B0B0), width: 1),
                  ),
                  contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                ),
              ),
              SizedBox(height: 24),
              Text(
                'Lampirkan Bukti Kwitansi / Dokumen',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              SizedBox(height: 8),
              if (_selectedFiles.isNotEmpty)
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _selectedFiles.map((PlatformFile file) {
                    return Container(
                      padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: AppColors.field,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            _isImageFile(file.extension) ? Icons.image_outlined : Icons.description_outlined,
                            size: 18,
                            color: AppColors.primary,
                          ),
                          SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              file.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 11, color: AppColors.textPrimary),
                            ),
                          ),
                          IconButton(
                            icon: Icon(Icons.close, size: 16, color: AppColors.danger),
                            onPressed: () => _removeFile(file),
                            padding: EdgeInsets.zero,
                            constraints: BoxConstraints(minWidth: 24, minHeight: 24),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                )
              else
                InkWell(
                  onTap: _pickFiles,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: EdgeInsets.symmetric(horizontal: 12, vertical: 16),
                    decoration: BoxDecoration(
                      color: AppColors.field,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: <Widget>[
                        Icon(Icons.attach_file, size: 20, color: AppColors.textSecondary),
                        SizedBox(width: 8),
                        Text(
                          'Lampirkan File',
                          style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ),
              SizedBox(height: 24),
            ],
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('Batal'),
          ),
          FilledButton(
            onPressed: () async {
              if (nominal.text.trim().isEmpty) {
                showError('Nominal klaim wajib diisi');
                return;
              }
              if (_selectedFiles.isEmpty) {
                showError('Silakan lampirkan setidaknya satu file bukti');
                return;
              }
              try {
                final String? token = await AppSession.resolveToken();
                final Uri uri = Uri.parse(ApiConfig.uri('medical_claims.php').toString());
                final request = http.MultipartRequest('POST', uri)
                  ..headers.addAll(ApiConfig.authHeaders(token))
                  ..fields['action'] = 'create'
                  ..fields['tanggal_berobat'] = tanggal.text.trim()
                  ..fields['nama_pasien'] = pasien.text.trim()
                  ..fields['hubungan_pasien'] = hubungan.text.trim()
                  ..fields['nama_rs'] = rs.text.trim()
                  ..fields['diagnosa'] = diagnosa.text.trim()
                  ..fields['nominal'] = nominal.text.trim();

                for (final PlatformFile file in _selectedFiles) {
                  final List<int> bytes = file.bytes ?? await File(file.path!).readAsBytes();
                  request.files.add(http.MultipartFile.fromBytes(
                    'receipt',
                    bytes,
                    filename: file.name,
                  ));
                }

                final http.StreamedResponse response = await request.send();
                final String responseBody = await response.stream.bytesToString();

                if (response.statusCode == 200 || response.statusCode == 201) {
                  if (context.mounted) Navigator.pop(context, true);
                } else {
                  showError('Gagal mengirim pengajuan: $responseBody');
                }
              } catch (e) {
                if (!mounted) return;
                showError('Gagal terhubung ke server: $e');
              }
            },
            child: Text('Kirim'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _fetch();
    AppToast.show('Pengajuan klaim berhasil dikirim', type: AppToast.typeFromMessage('Pengajuan klaim berhasil dikirim'));
  }

  Future<void> _proses(Map<String, dynamic> claim) async {
    final int id = int.tryParse((claim['id'] ?? '').toString()) ?? 0;
    if (id <= 0) return;
    final TextEditingController nominalDisetujui = TextEditingController();
    final TextEditingController catatan = TextEditingController();
    final String? aksi = await showDialog<String>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text('Proses Klaim'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TextField(
                controller: nominalDisetujui,
                decoration: InputDecoration(
                  labelText: 'Nominal Disetujui',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Color(0xFFB0B0B0), width: 1),
                  ),
                  contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                ),
                keyboardType: TextInputType.number,
              ),
              SizedBox(height: 14),
              TextField(
                controller: catatan,
                decoration: InputDecoration(
                  labelText: 'Catatan HR',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Color(0xFFB0B0B0), width: 1),
                  ),
                  contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                ),
              ),
            ],
          ),
        ),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.pop(context, 'reject'), child: Text('Tolak')),
          FilledButton(onPressed: () => Navigator.pop(context, 'approve'), child: Text('Setujui')),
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
                                      if ((claim['receipt'] ?? claim['attachment'] ?? claim['bukti'] ?? '').toString().isNotEmpty) ...<Widget>[
                                        const SizedBox(height: 8),
                                        OutlinedButton.icon(
                                          onPressed: () {
                                            final String filePath = (claim['receipt'] ?? claim['attachment'] ?? claim['bukti'] ?? '').toString();
                                            AppToast.show('Lampiran: $filePath', type: AppToast.typeFromMessage('Lampiran'));
                                          },
                                          icon: const Icon(Icons.attach_file, size: 16),
                                          label: const Text('Lihat Bukti'),
                                        ),
                                      ],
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