import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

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
    await _fetch();
  }

  String _statusApi(String label) {
    switch (label) {
      case 'Menunggu':
        return 'pending';
      case 'Disetujui':
        return 'approved';
      case 'Ditolak':
        return 'rejected';
      default:
        return '';
    }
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
      final String statusApi = _statusApi(_statusFilter);
      if (statusApi.isNotEmpty) params['status'] = statusApi;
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
        String msg = 'Gagal memuat medical claim (HTTP ${response.statusCode})';
        try {
          final dynamic d = jsonDecode(response.body);
          if (d is Map<String, dynamic>) {
            final String m = (d['message'] ?? d['error'] ?? '').toString().trim();
            if (m.isNotEmpty) msg = m;
          }
        } catch (_) {}
        setState(() {
          _error = msg;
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



  Future<void> _ajukan() async {
    final TextEditingController tanggal = TextEditingController(
      text: DateFormat('yyyy-MM-dd').format(DateTime.now()),
    );
    final TextEditingController pasien = TextEditingController();
    final TextEditingController hubungan = TextEditingController();
    final TextEditingController rs = TextEditingController();
    final TextEditingController diagnosa = TextEditingController();
    final TextEditingController nominal = TextEditingController();
    List<PlatformFile> selectedFiles = <PlatformFile>[];
    bool isSending = false;

    final bool? ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (BuildContext ctx, StateSetter setModalState) {
            Future<void> pickFiles() async {
              try {
                final FilePickerResult? result =
                    await FilePicker.platform.pickFiles(
                  type: FileType.custom,
                  allowedExtensions: const <String>[
                    'jpg', 'jpeg', 'png', 'webp', 'pdf', 'doc', 'docx'
                  ],
                  allowMultiple: true,
                );
                if (result != null) {
                  setModalState(() {
                    selectedFiles = result.files
                        .where((PlatformFile f) => f.name.isNotEmpty)
                        .toList();
                  });
                }
              } catch (_) {
                AppToast.error('Gagal memilih file');
              }
            }

            InputDecoration dec(String label) => InputDecoration(
                  labelText: label,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                );

            return Padding(
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                top: 16,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: AppColors.border,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Ajukan Medical Claim',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(controller: tanggal, decoration: dec('Tanggal Berobat (YYYY-MM-DD)')),
                    const SizedBox(height: 12),
                    TextField(controller: pasien, decoration: dec('Nama Pasien')),
                    const SizedBox(height: 12),
                    TextField(controller: hubungan, decoration: dec('Hubungan Pasien')),
                    const SizedBox(height: 12),
                    TextField(controller: rs, decoration: dec('Nama RS/Klinik')),
                    const SizedBox(height: 12),
                    TextField(controller: diagnosa, decoration: dec('Diagnosa')),
                    const SizedBox(height: 12),
                    TextField(
                      controller: nominal,
                      keyboardType: TextInputType.number,
                      decoration: dec('Nominal Klaim'),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Lampirkan Bukti Kwitansi / Dokumen',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (selectedFiles.isNotEmpty)
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: selectedFiles.map((PlatformFile file) {
                          return Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: AppColors.field,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Icon(
                                  _isImageFile(file.extension)
                                      ? Icons.image_outlined
                                      : Icons.description_outlined,
                                  size: 18,
                                  color: AppColors.primary,
                                ),
                                const SizedBox(width: 8),
                                ConstrainedBox(
                                  constraints: const BoxConstraints(maxWidth: 160),
                                  child: Text(
                                    file.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.close,
                                      size: 16, color: AppColors.danger),
                                  onPressed: () => setModalState(
                                      () => selectedFiles.remove(file)),
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(
                                      minWidth: 24, minHeight: 24),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      )
                    else
                      InkWell(
                        onTap: pickFiles,
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 16),
                          decoration: BoxDecoration(
                            color: AppColors.field,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: const Row(
                            children: <Widget>[
                              Icon(Icons.attach_file,
                                  size: 20, color: AppColors.textSecondary),
                              SizedBox(width: 8),
                              Text('Lampirkan File',
                                  style: TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textSecondary)),
                            ],
                          ),
                        ),
                      ),
                    if (selectedFiles.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 8),
                      TextButton.icon(
                        onPressed: pickFiles,
                        icon: const Icon(Icons.add),
                        label: const Text('Tambah File'),
                      ),
                    ],
                    const SizedBox(height: 20),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: OutlinedButton(
                            onPressed: isSending
                                ? null
                                : () => Navigator.pop(ctx, false),
                            child: const Text('Batal'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton(
                            onPressed: isSending
                                ? null
                                : () async {
                                    final String nominalText =
                                        nominal.text.trim().replaceAll(',', '');
                                    if (nominalText.isEmpty ||
                                        double.tryParse(nominalText) == null) {
                                      AppToast.warning(
                                          'Nominal klaim wajib diisi dengan benar');
                                      return;
                                    }
                                    if (selectedFiles.isEmpty) {
                                      AppToast.warning(
                                          'Silakan lampirkan setidaknya satu file bukti');
                                      return;
                                    }
                                    setModalState(() => isSending = true);
                                    try {
                                      final String? token =
                                          await AppSession.resolveToken();
                                      final Uri uri = ApiConfig.uri('medical_claims.php');
                                      final request =
                                          http.MultipartRequest('POST', uri)
                                            ..headers.addAll(
                                                ApiConfig.authHeaders(token))
                                            ..fields['action'] = 'create'
                                            ..fields['claim_date'] =
                                                tanggal.text.trim()
                                            ..fields['patient_name'] =
                                                pasien.text.trim()
                                            ..fields['patient_relation'] =
                                                hubungan.text.trim().isEmpty
                                                    ? 'Karyawan Sendiri'
                                                    : hubungan.text.trim()
                                            ..fields['hospital_name'] =
                                                rs.text.trim()
                                            ..fields['diagnosis'] =
                                                diagnosa.text.trim()
                                            ..fields['amount'] = nominalText;

                                      for (final PlatformFile file
                                          in selectedFiles) {
                                        final List<int> bytes = file.bytes ??
                                            await File(file.path!)
                                                .readAsBytes();
                                        request.files.add(
                                            http.MultipartFile.fromBytes(
                                          'receipt',
                                          bytes,
                                          filename: file.name,
                                        ));
                                      }

                                      final http.StreamedResponse response =
                                          await request.send();
                                      final String body = await response.stream
                                          .bytesToString();
                                      if (response.statusCode == 200 ||
                                          response.statusCode == 201) {
                                        if (ctx.mounted) {
                                          Navigator.pop(ctx, true);
                                        }
                                      } else {
                                        String msg =
                                            'Gagal mengirim pengajuan (HTTP ${response.statusCode})';
                                        try {
                                          final dynamic d = jsonDecode(body);
                                          if (d is Map<String, dynamic>) {
                                            final String m = (d['message'] ??
                                                    d['error'] ??
                                                    '')
                                                .toString()
                                                .trim();
                                            if (m.isNotEmpty) msg = m;
                                          }
                                        } catch (_) {}
                                        AppToast.error(msg);
                                      }
                                    } catch (e) {
                                      AppToast.error(
                                          'Gagal terhubung ke server');
                                    } finally {
                                      if (ctx.mounted) {
                                        setModalState(() => isSending = false);
                                      }
                                    }
                                  },
                            child: isSending
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2),
                                  )
                                : const Text('Kirim'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
    if (ok != true) return;
    await _fetch();
    AppToast.success('Pengajuan klaim berhasil dikirim');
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
      final String approved = nominalDisetujui.text.trim().replaceAll(',', '');
      final Map<String, dynamic> body = <String, dynamic>{
        'action': 'review',
        'id': id,
        'status': aksi == 'approve' ? 'approved' : 'rejected',
        'hr_notes': catatan.text.trim(),
      };
      if (approved.isNotEmpty) body['approved_amount'] = approved;
      final http.Response res = await http
          .post(
            ApiConfig.uri('medical_claims.php'),
            headers: ApiConfig.authHeaders(token),
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 20));
      if (res.statusCode >= 200 && res.statusCode < 300) {
        AppToast.success(aksi == 'approve' ? 'Klaim disetujui.' : 'Klaim ditolak.');
      } else {
        String msg = 'Gagal memproses klaim (HTTP ${res.statusCode})';
        try {
          final dynamic d = jsonDecode(res.body);
          if (d is Map<String, dynamic>) {
            final String m = (d['message'] ?? d['error'] ?? '').toString().trim();
            if (m.isNotEmpty) msg = m;
          }
        } catch (_) {}
        AppToast.error(msg);
      }
      await _fetch();
    } catch (_) {
      AppToast.error('Gagal terhubung ke server.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final double totalDiajukan = _claims.fold<double>(
      0,
      (double s, Map<String, dynamic> c) =>
          s +
          (double.tryParse(
                  (c['amount'] ?? c['nominal'] ?? c['nominal_klaim'] ?? '0')
                      .toString()) ??
              0),
    );
    final double totalDisetujui = _claims.fold<double>(
      0,
      (double s, Map<String, dynamic> c) =>
          s +
          (double.tryParse(
                  (c['approved_amount'] ?? c['nominal_disetujui'] ?? '0')
                      .toString()) ??
              0),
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
                                        (claim['patient_name'] ?? claim['nama_pasien'] ?? '').toString(),
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text('Status: $status'),
                                      Text(
                                        'Diajukan: ${(claim['amount'] ?? claim['nominal'] ?? claim['nominal_klaim'] ?? 0).toString()}',
                                      ),
                                      Text(
                                        'Disetujui: ${(claim['approved_amount'] ?? claim['nominal_disetujui'] ?? 0).toString()}',
                                      ),
                                      if ((claim['hr_notes'] ?? claim['catatan_hr'] ?? claim['catatan'] ?? '')
                                          .toString()
                                          .isNotEmpty)
                                        Text(
                                          'Catatan HR: ${(claim['hr_notes'] ?? claim['catatan_hr'] ?? claim['catatan']).toString()}',
                                        ),
                                      if ((claim['receipt_path'] ?? claim['receipt'] ?? claim['attachment'] ?? claim['bukti'] ?? '')
                                          .toString()
                                          .isNotEmpty) ...<Widget>[
                                        const SizedBox(height: 8),
                                        OutlinedButton.icon(
                                          onPressed: () async {
                                            final String raw = (claim['receipt_path'] ??
                                                    claim['receipt'] ??
                                                    claim['attachment'] ??
                                                    claim['bukti'] ??
                                                    '')
                                                .toString()
                                                .trim();
                                            if (raw.isEmpty) return;
                                            final Uri uri = raw.startsWith('http')
                                                ? Uri.parse(raw)
                                                : ApiConfig.uri(raw.startsWith('/') ? raw.substring(1) : raw);
                                            if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
                                              AppToast.error('Gagal membuka bukti.');
                                            }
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