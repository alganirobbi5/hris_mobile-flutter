import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

import '../models/lampiran_pengumuman.dart';
import '../widgets/lampiran_preview.dart';

import '../config/api_config.dart';
import '../services/app_session.dart';
import '../services/employee_request.dart';
import '../theme/app_theme.dart';
import '../widgets/animated_empty_state.dart';
import '../widgets/glass_app_bar.dart';
import '../widgets/section_card.dart';
import '../widgets/app_toast.dart';
import 'riwayat_detail_screen.dart';
import '../services/notif_badge_service.dart';

class MedicalClaimScreen extends StatefulWidget {
  const MedicalClaimScreen({super.key});

  @override
  State<MedicalClaimScreen> createState() => _MedicalClaimScreenState();
}

class _RupiahInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final String digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return const TextEditingValue();
    final String formatted = _formatRupiahDigits(digits);
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }

  static String _formatRupiahDigits(String digits) {
    final String clean = digits.replaceAll(RegExp(r'[^0-9]'), '');
    if (clean.isEmpty) return '';
    final StringBuffer buf = StringBuffer();
    for (int i = 0; i < clean.length; i++) {
      final int fromEnd = clean.length - i;
      buf.write(clean[i]);
      if (fromEnd > 1 && fromEnd % 3 == 1) buf.write('.');
    }
    return buf.toString();
  }
}

String _rupiahLabel(dynamic value) {
  final String raw = (value ?? '').toString().trim();
  if (raw.isEmpty) return 'Rp 0';
  final double? n = double.tryParse(
    raw.replaceAll('.', '').replaceAll(',', '.'),
  );
  final int intVal =
      n?.round() ?? int.tryParse(raw.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
  return 'Rp ${_RupiahInputFormatter._formatRupiahDigits(intVal.toString())}';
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
    NotifBadgeService.tandaiDibaca('medical');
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
            ApiConfig.uri('medical_claims.php')
                .replace(queryParameters: params.isEmpty ? null : params),
            headers: ApiConfig.authHeaders(token),
          )
          .timeout(const Duration(seconds: 20));
      if (!mounted) return;
      if (response.statusCode != 200) {
        String msg = 'Gagal memuat medical claim (HTTP ${response.statusCode})';
        try {
          final dynamic d = jsonDecode(response.body);
          if (d is Map<String, dynamic>) {
            final String m = (d['message'] ?? d['error'] ?? '')
                .toString()
                .trim();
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
    if (raw == '2' || raw == 'approved' || raw == 'disetujui') {
      return 'Disetujui';
    }
    if (raw == '3' || raw == 'rejected' || raw == 'ditolak') return 'Ditolak';
    if (raw == 'hold' || raw == 'jeda' || raw == 'ditunda') return 'Jeda';
    return 'Menunggu';
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'Disetujui':
        return AppColors.success;
      case 'Ditolak':
        return AppColors.danger;
      case 'Jeda':
        return AppColors.warning;
      default:
        return AppColors.pending;
    }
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
                final FilePickerResult? result = await FilePicker.platform
                    .pickFiles(
                      // FileType.image tidak mendukung allowedExtensions;
                      // penyaringan format dilakukan setelah file dipilih.
                      type: FileType.image,
                      allowMultiple: true,
                      withData: true,
                    );
                if (result != null) {
                  const Set<String> izinFoto = <String>{
                    'jpg',
                    'jpeg',
                    'png',
                    'webp',
                  };
                  final List<PlatformFile> foto = result.files
                      .where(
                        (PlatformFile f) =>
                            f.name.isNotEmpty &&
                            izinFoto.contains(
                              (f.extension ?? f.name.split('.').last)
                                  .toLowerCase()
                                  .trim(),
                            ),
                      )
                      .toList();
                  if (foto.isEmpty && result.files.isNotEmpty) {
                    AppToast.warning(
                      'Lampiran medical claim hanya boleh foto JPG, PNG, atau WEBP',
                    );
                    return;
                  }
                  setModalState(() => selectedFiles = foto);
                }
              } catch (_) {
                AppToast.error('Gagal memilih foto');
              }
            }

            InputDecoration dec(String label) => InputDecoration(
              labelText: label,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 14,
              ),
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
                    TextField(
                      controller: tanggal,
                      decoration: dec('Tanggal Berobat (YYYY-MM-DD)'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: pasien,
                      decoration: dec('Nama Pasien'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: hubungan,
                      decoration: dec('Hubungan Pasien'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: rs,
                      decoration: dec('Nama RS/Klinik'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: diagnosa,
                      decoration: dec('Diagnosa'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: nominal,
                      keyboardType: TextInputType.number,
                      inputFormatters: <TextInputFormatter>[
                        FilteringTextInputFormatter.digitsOnly,
                        _RupiahInputFormatter(),
                      ],
                      decoration: dec('Nominal Klaim')
                          .copyWith(prefixText: 'Rp '),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Lampirkan Foto Bukti Kwitansi',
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
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.field,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                InkWell(
                                  onTap: () =>
                                      LampiranPreview.bukaFile(context, file),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(6),
                                        child: SizedBox(
                                          width: 30,
                                          height: 30,
                                          child: LampiranFileThumb(
                                            file: file,
                                            width: 30,
                                            height: 30,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      ConstrainedBox(
                                        constraints: const BoxConstraints(
                                          maxWidth: 160,
                                        ),
                                        child: Text(
                                          file.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontSize: 11),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(
                                    Icons.close,
                                    size: 16,
                                    color: AppColors.danger,
                                  ),
                                  onPressed: () => setModalState(
                                    () => selectedFiles.remove(file),
                                  ),
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(
                                    minWidth: 24,
                                    minHeight: 24,
                                  ),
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
                            horizontal: 12,
                            vertical: 16,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.field,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: const Row(
                            children: <Widget>[
                              Icon(
                                Icons.attach_file,
                                size: 20,
                                color: AppColors.textSecondary,
                              ),
                              SizedBox(width: 8),
                              Text(
                                'Lampirkan Foto',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    if (selectedFiles.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 8),
                      TextButton.icon(
                        onPressed: pickFiles,
                        icon: const Icon(Icons.add),
                        label: const Text('Tambah Foto'),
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
                                    final String nominalText = nominal.text
                                        .replaceAll(RegExp(r'[^0-9]'), '');
                                    if (nominalText.isEmpty ||
                                        int.tryParse(nominalText) == null ||
                                        int.parse(nominalText) <= 0) {
                                      AppToast.warning(
                                        'Nominal klaim wajib diisi dengan benar',
                                      );
                                      return;
                                    }
                                    if (selectedFiles.isEmpty) {
                                      AppToast.warning(
                                        'Silakan lampirkan setidaknya satu foto bukti',
                                      );
                                      return;
                                    }
                                    setModalState(() => isSending = true);
                                    try {
                                      final String? token =
                                          await AppSession.resolveToken();
                                      final Uri uri = ApiConfig.uri(
                                        'medical_claims.php',
                                      );
                                      final request =
                                          http.MultipartRequest('POST', uri)
                                            ..headers.addAll(
                                              ApiConfig.authHeadersMultipart(
                                                token,
                                              ),
                                            )
                                            ..fields['action'] = 'create'
                                            ..fields['claim_date'] = tanggal
                                                .text
                                                .trim()
                                            ..fields['patient_name'] = pasien
                                                .text
                                                .trim()
                                            ..fields['patient_relation'] =
                                                hubungan.text.trim().isEmpty
                                                ? 'Karyawan Sendiri'
                                                : hubungan.text.trim()
                                            ..fields['hospital_name'] = rs.text
                                                .trim()
                                            ..fields['diagnosis'] = diagnosa
                                                .text
                                                .trim()
                                            ..fields['amount'] = nominalText;

                                      for (final PlatformFile file
                                          in selectedFiles) {
                                        await EmployeeRequest.attachPlatformFile(
                                          request,
                                          file,
                                          fieldNames: const <String>[
                                            'receipt[]',
                                          ],
                                        );
                                      }

                                      final http.StreamedResponse response =
                                          await request.send().timeout(
                                            const Duration(seconds: 60),
                                          );
                                      final String body = await response.stream
                                          .bytesToString();
                                      dynamic d;
                                      try {
                                        d = jsonDecode(body);
                                      } catch (_) {}
                                      final Map<String, dynamic> dm =
                                          d is Map<String, dynamic>
                                          ? d
                                          : <String, dynamic>{};
                                      final dynamic statusRaw = dm['status'];
                                      final bool statusOk =
                                          statusRaw == true ||
                                          statusRaw == 1 ||
                                          statusRaw?.toString().toLowerCase() ==
                                              'true' ||
                                          statusRaw?.toString().toLowerCase() ==
                                              'success';
                                      final bool ok =
                                          (response.statusCode >= 200 &&
                                              response.statusCode < 300) &&
                                          (statusRaw == null
                                              ? dm['success'] != false
                                              : statusOk);
                                      if (ok) {
                                        if (ctx.mounted) {
                                          Navigator.pop(ctx, true);
                                        }
                                      } else {
                                        final String m =
                                            (dm['message'] ?? dm['error'] ?? '')
                                                .toString()
                                                .trim();
                                        AppToast.error(
                                          m.isNotEmpty
                                              ? m
                                              : 'Gagal mengirim pengajuan (HTTP ${response.statusCode})',
                                        );
                                      }
                                    } catch (e) {
                                      AppToast.error(
                                        'Gagal terhubung ke server',
                                      );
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
                                      strokeWidth: 2,
                                    ),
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

  Future<Map<String, dynamic>?> _proses(Map<String, dynamic> claim) async {
    final int id = int.tryParse((claim['id'] ?? '').toString()) ?? 0;
    if (id <= 0) return null;
    final String statusRaw = (claim['status'] ?? '')
        .toString()
        .trim()
        .toLowerCase();
    final bool bisaJeda = statusRaw == 'pending' || statusRaw == 'menunggu';
    final TextEditingController nominalDisetujui = TextEditingController();
    final TextEditingController catatan = TextEditingController(
      text: (claim['hr_notes'] ?? claim['catatan_hr'] ?? '').toString(),
    );
    final String? aksi = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext ctx) {
        String? errorNominal;
        String? errorCatatan;
        return StatefulBuilder(
          builder: (BuildContext ctx, StateSetter setSheetState) {
            void pilih(String aksi) {
              final bool nominalValid = nominalDisetujui.text
                  .replaceAll(RegExp(r'[^0-9]'), '')
                  .isNotEmpty;
              final bool catatanValid = catatan.text.trim().isNotEmpty;
              if (aksi != 'hold' && (!nominalValid || !catatanValid)) {
                setSheetState(() {
                  errorNominal = nominalValid ? null : 'Nominal wajib diisi';
                  errorCatatan = catatanValid ? null : 'Alasan wajib diisi';
                });
                return;
              }
              Navigator.pop(ctx, aksi);
            }

            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                16,
                20,
                20 + MediaQuery.of(ctx).viewInsets.bottom,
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
                    const SizedBox(height: 16),
                    const Text(
                      'Proses Klaim Medical',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      (claim['patient_name'] ?? claim['nama_pasien'] ?? '-')
                          .toString(),
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Nominal dan alasan wajib diisi untuk Setujui atau Tolak. '
                      'Jeda boleh dikosongkan.',
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.45,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: nominalDisetujui,
                      onChanged: (_) {
                        if (errorNominal != null) {
                          setSheetState(() => errorNominal = null);
                        }
                      },
                      decoration: InputDecoration(
                        labelText: 'Nominal',
                        prefixText: 'Rp ',
                        errorText: errorNominal,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 14,
                        ),
                      ),
                      keyboardType: TextInputType.number,
                      inputFormatters: <TextInputFormatter>[
                        FilteringTextInputFormatter.digitsOnly,
                        _RupiahInputFormatter(),
                      ],
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: catatan,
                      maxLines: 3,
                      onChanged: (_) {
                        if (errorCatatan != null) {
                          setSheetState(() => errorCatatan = null);
                        }
                      },
                      decoration: InputDecoration(
                        labelText: 'Alasan / Catatan HR',
                        alignLabelWithHint: true,
                        errorText: errorCatatan,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 14,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => pilih('reject'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.danger,
                              side: const BorderSide(color: AppColors.danger),
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                            child: const Text('Tolak'),
                          ),
                        ),
                        if (bisaJeda) ...<Widget>[
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => pilih('hold'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.pending,
                                side: const BorderSide(
                                  color: AppColors.pending,
                                ),
                                padding:
                                    const EdgeInsets.symmetric(vertical: 14),
                              ),
                              child: const Text('Jeda'),
                            ),
                          ),
                        ],
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton(
                            onPressed: () => pilih('approve'),
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                            child: const Text('Setujui'),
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
    if (aksi == null) return null;
    try {
      final String? token = await AppSession.resolveToken();
      final String approved = nominalDisetujui.text.replaceAll(
        RegExp(r'[^0-9]'),
        '',
      );
      final Map<String, dynamic> body = <String, dynamic>{
        'action': 'review',
        'id': id,
        'status': aksi == 'approve'
            ? 'approved'
            : aksi == 'hold'
            ? 'hold'
            : 'rejected',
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
        AppToast.success(
          aksi == 'approve'
              ? 'Klaim disetujui.'
              : aksi == 'hold'
              ? 'Klaim dijeda.'
              : 'Klaim ditolak.',
        );
        dynamic d;
        try {
          d = jsonDecode(res.body);
        } catch (_) {}
        Map<String, dynamic> updated = <String, dynamic>{
          ...claim,
          'status': body['status'],
          'hr_notes': catatan.text.trim(),
          if (approved.isNotEmpty) 'approved_amount': approved,
        };
        if (d is Map<String, dynamic>) {
          final dynamic data = d['data'] ?? d['claim'];
          if (data is Map<String, dynamic>) {
            updated = <String, dynamic>{
              ...updated,
              ...data,
              'status': data['status'] ?? body['status'],
            };
          }
        }
        if (mounted) {
          final dynamic targetId = claim['id'] ?? claim['claim_id'];
          setState(() {
            final List<Map<String, dynamic>> next =
                List<Map<String, dynamic>>.from(_claims);
            final int index = next.indexWhere(
              (Map<String, dynamic> c) => (c['id'] ?? c['claim_id']) == targetId,
            );
            if (index >= 0) next[index] = updated;
            _claims = next;
          });
        }
        await _fetch();
        return updated;
      } else {
        String msg = 'Gagal memproses klaim (HTTP ${res.statusCode})';
        try {
          final dynamic d = jsonDecode(res.body);
          if (d is Map<String, dynamic>) {
            final String m = (d['message'] ?? d['error'] ?? '')
                .toString()
                .trim();
            if (m.isNotEmpty) msg = m;
          }
        } catch (_) {}
        AppToast.error(msg);
      }
      await _fetch();
    } catch (_) {
      AppToast.error('Gagal terhubung ke server.');
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final int menunggu = _claims
        .where((Map<String, dynamic> c) => _statusLabel(c) == 'Menunggu')
        .length;
    final int disetujui = _claims
        .where((Map<String, dynamic> c) => _statusLabel(c) == 'Disetujui')
        .length;
    final int ditolak = _claims
        .where((Map<String, dynamic> c) => _statusLabel(c) == 'Ditolak')
        .length;

    return Scaffold(
      appBar: const GlassAppBar(title: Text('Medical Claim')),
      floatingActionButton: !_isHr
          ? FloatingActionButton.extended(
              onPressed: _ajukan,
              icon: const Icon(Icons.add),
              label: const Text('Ajukan Medical Claim'),
            )
          : null,
      body: SafeArea(
        top: false,
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.all(12),
              child: _StatusSummary(
                menunggu: menunggu,
                disetujui: disetujui,
                ditolak: ditolak,
                totalPengajuan: _claims.length,
              ),
            ),
            if (_isHr)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: DropdownButtonFormField<String>(
                  initialValue: _statusFilter,
                  items: _statusList
                      .map(
                        (String v) =>
                            DropdownMenuItem<String>(value: v, child: Text(v)),
                      )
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
                  : _claims.isEmpty
                  ? const Center(
                      child: AnimatedEmptyState(
                        message: 'Masih kosong nihhh',
                        description:
                            'Belum ada pengajuan medical claim untuk ditampilkan.',
                        emoji: '😕',
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _fetch,
                      child: ListView.builder(
                        itemCount: _claims.length,
                        itemBuilder: (BuildContext context, int index) {
                          final Map<String, dynamic> claim = _claims[index];
                          RiwayatDetailScreen buildDetail(
                            Map<String, dynamic> current,
                          ) {
                            final String status = _statusLabel(current);
                            final Color statusColor = status == 'Disetujui'
                                ? AppColors.success
                                : status == 'Ditolak'
                                ? AppColors.danger
                                : status == 'Jeda'
                                ? Colors.orange
                                : AppColors.pending;
                            final String pasien =
                                (current['patient_name'] ??
                                        current['nama_pasien'] ??
                                        '-')
                                    .toString();
                            final String tanggal =
                                (current['claim_date'] ??
                                        current['tanggal'] ??
                                        current['created_at'] ??
                                        '')
                                    .toString();
                            final String nominalPengajuan = _rupiahLabel(
                              current['amount'] ??
                                  current['nominal'] ??
                                  current['nominal_klaim'] ??
                                  0,
                            );
                            final dynamic approvedRaw = current['approved_amount'] ?? current['nominal_disetujui'];
                            final String approvedText = (approvedRaw ?? '').toString().trim();
                            final bool hasApproved = approvedText.isNotEmpty && approvedText != '0' && approvedText.toLowerCase() != 'null';
                            final String nominal = hasApproved ? _rupiahLabel(approvedRaw) : nominalPengajuan;
                            final String catatan =
                                (current['hr_notes'] ??
                                        current['catatan_hr'] ??
                                        current['catatan'] ??
                                        '')
                                    .toString();
                            final String bukti =
                                (current['receipt_url'] ??
                                        current['receipt_path'] ??
                                        current['receipt'] ??
                                        current['attachment'] ??
                                        current['bukti'] ??
                                        '')
                                    .toString()
                                    .trim();
                            final LampiranPengumuman? lampiranBukti =
                                bukti.isEmpty || bukti.toLowerCase() == 'null'
                                ? null
                                : LampiranPengumuman.fromJsonValue(
                                    bukti,
                                    namaFileFallback:
                                        (current['receipt_name'] ??
                                                'Bukti Klaim')
                                            .toString(),
                                  );
                            final String applicantName = _isHr
                                ? (current['employee_name'] ??
                                          current['nama_karyawan'] ??
                                          'Karyawan')
                                      .toString()
                                : ((current['employee_name'] ??
                                            current['nama_karyawan'] ??
                                            AppSession.name ??
                                            'Saya')
                                        .toString());
                            final String approverName = (current['approved_by_name'] ??
                                        current['approver_name'] ??
                                        current['processed_by_name'] ??
                                        'HR')
                                    .toString()
                                    .trim();
                            final String submitDate = RiwayatDetailScreen.formatDate(tanggal);
                            return RiwayatDetailScreen(
                              title: pasien,
                              category: 'Medical Claim',
                              medicalStyle: true,
                              showStatusBadge: false,
                              dateLabel: submitDate,
                              statusLabel: status,
                              statusColor: statusColor,
                              author: 'Dituju ke HR',
                              authorIcon: Icons.badge_outlined,
                              items: <RiwayatDetailItem>[
                                RiwayatDetailItem(
                                  label: 'Pengaju',
                                  value: applicantName,
                                ),
                                if ((current['diagnosis'] ??
                                        current['diagnosa'] ??
                                        '')
                                    .toString()
                                    .trim()
                                    .isNotEmpty)
                                  RiwayatDetailItem(
                                    label: 'Diagnosa',
                                    value:
                                        (current['diagnosis'] ??
                                                current['diagnosa'])
                                            .toString(),
                                  ),
                                if ((current['hospital_name'] ??
                                        current['nama_rs'] ??
                                        '')
                                    .toString()
                                    .trim()
                                    .isNotEmpty)
                                  RiwayatDetailItem(
                                    label: 'RS/Klinik',
                                    value:
                                        (current['hospital_name'] ??
                                                current['nama_rs'])
                                            .toString(),
                                  ),
                              ],
                              processStatus: status,
                              processReason: catatan.isNotEmpty ? catatan : null,
                              processSubmissionTime: submitDate,
                              processSubmissionSubtitle: submitDate,
                              processLeaderName: approverName.isEmpty ? 'HR' : approverName,
                              processApproverName: approverName.isEmpty ? 'HR' : approverName,
                              processPendingSubtitle: 'Belum dilihat oleh HR',
                              processApprovedSubtitle: 'Telah disetujui oleh ${approverName.isEmpty ? 'HR' : approverName} dengan nominal $nominal',
                              processRejectedSubtitle: 'Ditolak oleh ${approverName.isEmpty ? 'HR' : approverName}',
                              processReplyTitle: 'BALASAN HR',
                              processReplyActor: 'HR',
                              applicantReason: (current['note'] ?? current['keterangan'] ?? current['description'] ?? '').toString(),
                              showApplicantReason: true,
                              attachment: lampiranBukti != null
                                  ? LampiranPreview(
                                      lampiran: lampiranBukti,
                                      height: 180,
                                      allowPlayback: true,
                                      allowOpen: true,
                                      showDownload: true,
                                      showShare: true,
                                    )
                                  : null,
                              actions: <Widget>[
                                if (_isHr &&
                                    status != 'Disetujui' &&
                                    status != 'Ditolak')
                                  FilledButton.icon(
                                    onPressed: () async {
                                      final Map<String, dynamic>? updated =
                                          await _proses(current);
                                      if (updated != null && context.mounted) {
                                        Navigator.pushReplacement(
                                          context,
                                          MaterialPageRoute<void>(
                                            builder: (_) =>
                                                buildDetail(updated),
                                          ),
                                        );
                                      }
                                    },
                                    icon: const Icon(
                                      Icons.fact_check_outlined,
                                      size: 16,
                                    ),
                                    label: const Text('Proses Claim'),
                                  ),
                              ],
                            );
                          }

                          final RiwayatDetailScreen detail = buildDetail(claim);
                          final String nominal = _rupiahLabel(
                            claim['amount'] ??
                                claim['nominal'] ??
                                claim['nominal_klaim'] ??
                                0,
                          );
                          final String cardStatus = _statusLabel(claim);
                          final Color cardStatusColor = _statusColor(cardStatus);
                          return Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            child: _MedicalEnvelopeCard(
                              title: detail.title,
                              subtitle: nominal,
                              dateLabel: detail.dateLabel,
                              statusLabel: cardStatus,
                              statusColor: cardStatusColor,
                              onTap: () async {
                                await Navigator.push(
                                  context,
                                  MaterialPageRoute<void>(
                                    builder: (_) => detail,
                                  ),
                                );
                                if (mounted) await _fetch();
                              },
                              trailing: _isHr &&
                                      _statusLabel(claim) != 'Disetujui' &&
                                      _statusLabel(claim) != 'Ditolak'
                                  ? IconButton(
                                      padding: EdgeInsets.zero,
                                      visualDensity: VisualDensity.compact,
                                      tooltip: 'Proses',
                                      icon: const Icon(
                                        Icons.fact_check_outlined,
                                        size: 18,
                                        color: AppColors.textSecondary,
                                      ),
                                      onPressed: () async {
                                        final Map<String, dynamic>? updated =
                                            await _proses(claim);
                                        if (updated != null && context.mounted) {
                                          await Navigator.push(
                                            context,
                                            MaterialPageRoute<void>(
                                              builder: (_) =>
                                                  buildDetail(updated),
                                            ),
                                          );
                                          if (mounted) await _fetch();
                                        }
                                      },
                                    )
                                  : null,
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

class _StatusSummary extends StatelessWidget {
  const _StatusSummary({
    required this.menunggu,
    required this.disetujui,
    required this.ditolak,
    required this.totalPengajuan,
  });

  final int menunggu;
  final int disetujui;
  final int ditolak;
  final int totalPengajuan;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              const Text(
                'Status Pengajuan',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.pending.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: AppColors.pending.withValues(alpha: 0.45),
                  ),
                ),
                child: Text(
                  'Total: $totalPengajuan',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: _StatusCount(
                  label: 'Menunggu',
                  count: menunggu,
                  color: AppColors.pending,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _StatusCount(
                  label: 'Disetujui',
                  count: disetujui,
                  color: AppColors.success,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _StatusCount(
                  label: 'Ditolak',
                  count: ditolak,
                  color: AppColors.danger,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatusCount extends StatelessWidget {
  const _StatusCount({
    required this.label,
    required this.count,
    required this.color,
  });

  final String label;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            count.toString(),
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _MedicalEnvelopeCard extends StatelessWidget {
  const _MedicalEnvelopeCard({
    required this.title,
    required this.subtitle,
    required this.dateLabel,
    required this.statusLabel,
    required this.statusColor,
    required this.onTap,
    this.trailing,
  });

  final String title;
  final String subtitle;
  final String dateLabel;
  final String statusLabel;
  final Color statusColor;
  final Future<void> Function() onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Ink(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: statusColor.withValues(alpha: 0.18)),
            boxShadow: const <BoxShadow>[
              BoxShadow(
                color: Color(0x0C0F172A),
                blurRadius: 14,
                offset: Offset(0, 6),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Column(
              children: <Widget>[
                SizedBox(
                  height: 38,
                  child: Stack(
                    children: <Widget>[
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _EnvelopeFlapPainter(color: statusColor),
                        ),
                      ),
                      Positioned(
                        left: 14,
                        top: 10,
                        child: Row(
                          children: <Widget>[
                            Icon(
                              Icons.mark_email_unread_outlined,
                              size: 13,
                              color: statusColor,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'MEDICAL CLAIM',
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.4,
                                color: statusColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Positioned(
                        right: 14,
                        top: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: statusColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: statusColor.withValues(alpha: 0.24),
                            ),
                          ),
                          child: Text(
                            statusLabel,
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              color: statusColor,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
                  child: Row(
                    children: <Widget>[
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: statusColor.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: Icon(
                          Icons.local_hospital_outlined,
                          size: 21,
                          color: statusColor,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'Nominal: $subtitle',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: <Widget>[
                                const Icon(
                                  Icons.calendar_today_outlined,
                                  size: 11,
                                  color: AppColors.textSecondary,
                                ),
                                const SizedBox(width: 5),
                                Expanded(
                                  child: Text(
                                    dateLabel,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      trailing ??
                          const Icon(
                            Icons.chevron_right_rounded,
                            size: 20,
                            color: AppColors.textSecondary,
                          ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EnvelopeFlapPainter extends CustomPainter {
  const _EnvelopeFlapPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final Path flap = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width / 2, 24)
      ..lineTo(size.width, 0)
      ..close();
    canvas.drawPath(
      flap,
      Paint()..color = color.withValues(alpha: 0.07),
    );
    final Paint line = Paint()
      ..color = color.withValues(alpha: 0.22)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;
    canvas.drawLine(Offset.zero, Offset(size.width / 2, 24), line);
    canvas.drawLine(Offset(size.width, 0), Offset(size.width / 2, 24), line);
  }

  @override
  bool shouldRepaint(_EnvelopeFlapPainter oldDelegate) =>
      oldDelegate.color != color;
}
