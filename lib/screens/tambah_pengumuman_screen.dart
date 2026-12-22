import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../widgets/glass_app_bar.dart';

import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import '../services/app_session.dart';
import '../services/employee_request.dart';
import '../services/karyawan_service.dart';
import '../models/lampiran_pengumuman.dart';
import '../theme/app_theme.dart';
import '../utils/platform_file_io.dart' as platform_file;
import '../widgets/app_toast.dart';
import '../widgets/app_text_field.dart';
import '../widgets/lampiran_preview.dart';
import '../widgets/primary_button.dart';

class _LampiranDraft {
  const _LampiranDraft({required this.lampiran, this.file});
  final LampiranPengumuman lampiran;
  final PlatformFile? file;
}

class _DivisionOption {
  const _DivisionOption({required this.id, required this.name});
  final int id;
  final String name;
}

class TambahPengumumanScreen extends StatefulWidget {
  const TambahPengumumanScreen({
    super.key,
    this.id,
    this.judulAwal,
    this.isiAwal,
    this.lampiranAwal,
    this.namaLampiranAwal,
    this.nomorAwal,
    this.targetModeAwal,
    this.targetDivisionIdAwal,
    this.targetEmployeeIdsAwal,
    this.allowCommentsAwal,
  });

  final int? id;
  final String? judulAwal;
  final String? isiAwal;
  final String? lampiranAwal;
  final String? namaLampiranAwal;
  final String? nomorAwal;
  final String? targetModeAwal;
  final int? targetDivisionIdAwal;
  final List<int>? targetEmployeeIdsAwal;
  final bool? allowCommentsAwal;

  bool get isEdit => id != null;

  @override
  State<TambahPengumumanScreen> createState() => _TambahPengumumanScreenState();
}

class _TambahPengumumanScreenState extends State<TambahPengumumanScreen> {
  late final TextEditingController _titleController;
  late final TextEditingController _messageController;
  final List<_LampiranDraft> _lampiranDrafts = <_LampiranDraft>[];
  bool _isLoading = false;
  String _targetType = 'all'; // all | division | selected
  int? _targetDivisionId;
  bool _allowComments = true;
  List<_DivisionOption> _divisiOptions = const <_DivisionOption>[];
  List<KaryawanItem> _karyawan = const <KaryawanItem>[];
  final Set<int> _selectedKaryawan = <int>{};
  final TextEditingController _filterDivisiController = TextEditingController();
  final TextEditingController _filterDepartemenController =
      TextEditingController();
  final TextEditingController _filterPosisiController = TextEditingController();
  final TextEditingController _filterJabatanController =
      TextEditingController();
  final TextEditingController _filterNamaController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.judulAwal ?? '');
    _messageController = TextEditingController(text: widget.isiAwal ?? '');
    _lampiranDrafts.addAll(
      LampiranPengumuman.listFromJsonValue(
        widget.lampiranAwal,
        namaFileFallback: widget.namaLampiranAwal,
      ).map((LampiranPengumuman l) => _LampiranDraft(lampiran: l)),
    );
    final String mode = (widget.targetModeAwal ?? 'all').toLowerCase();
    _targetType = mode == 'division' || mode == 'divisi'
        ? 'division'
        : mode == 'selected' || mode == 'karyawan'
        ? 'selected'
        : 'all';
    _targetDivisionId = widget.targetDivisionIdAwal;
    _selectedKaryawan.addAll(widget.targetEmployeeIdsAwal ?? const <int>[]);
    _allowComments = widget.allowCommentsAwal ?? true;
    _fetchKaryawan();
    _fetchDivisi();
  }

  Future<void> _fetchKaryawan() async {
    try {
      final List<KaryawanItem> hasil = await KaryawanService.fetchAll();
      if (!mounted) return;
      setState(() => _karyawan = hasil);
    } catch (_) {}
  }

  int? _toInt(dynamic v) {
    if (v is int) return v;
    return int.tryParse(v?.toString().trim() ?? '');
  }

  String _toText(dynamic v) {
    if (v == null) return '';
    final String t = v.toString().trim();
    return t.toLowerCase() == 'null' ? '' : t;
  }

  Future<void> _fetchDivisi() async {
    try {
      final String? token = await AppSession.resolveToken();
      final http.Response response = await http
          .get(
            ApiConfig.uri('divisions.php'),
            headers: ApiConfig.authHeaders(token),
          )
          .timeout(const Duration(seconds: 20));
      if (response.statusCode != 200) return;
      final dynamic decoded = jsonDecode(response.body);
      dynamic raw = decoded;
      if (decoded is Map<String, dynamic>) {
        raw =
            decoded['data'] ??
            decoded['divisions'] ??
            decoded['result'] ??
            decoded['items'];
      }
      if (raw is! List) return;
      final List<_DivisionOption> out = <_DivisionOption>[];
      for (final dynamic item in raw) {
        if (item is! Map) continue;
        final Map<String, dynamic> m = Map<String, dynamic>.from(item);
        final int id = _toInt(m['id'] ?? m['division_id']) ?? 0;
        final String name = _toText(
          m['name'] ?? m['nama'] ?? m['division'] ?? m['divisi'],
        );
        if (id > 0 && name.isNotEmpty) {
          out.add(_DivisionOption(id: id, name: name));
        }
      }
      if (!mounted) return;
      setState(() => _divisiOptions = out);
    } catch (_) {}
  }

  @override
  void dispose() {
    _titleController.dispose();
    _messageController.dispose();
    _filterDivisiController.dispose();
    _filterDepartemenController.dispose();
    _filterPosisiController.dispose();
    _filterJabatanController.dispose();
    _filterNamaController.dispose();
    super.dispose();
  }

  Future<void> _pilihLampiran() async {
    try {
      final FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.any,
        allowMultiple: true,
        withData: kIsWeb,
      );
      if (!mounted || result == null || result.files.isEmpty) return;
      for (final PlatformFile file in result.files) {
        final String? safePath = kIsWeb ? null : file.path;
        if (!kIsWeb && (safePath == null || safePath.isEmpty)) {
          AppToast.error('Gagal membaca file: ${file.name}');
          continue;
        }
        final bool perluPratinjau = kIsWeb || file.size <= 4 * 1024 * 1024;
        List<int>? bytes = perluPratinjau ? file.bytes : null;
        if (perluPratinjau && bytes == null && !kIsWeb && safePath != null) {
          bytes = await platform_file.readFileBytes(safePath);
        }
        final List<int>? isiFile = bytes;
        final String ext = (file.extension ?? '').toLowerCase();
        final String mime = _mimeFromExtension(ext);
        final PlatformFile picked = PlatformFile(
          name: file.name,
          size: isiFile?.length ?? file.size,
          bytes: isiFile == null ? null : Uint8List.fromList(isiFile),
          path: safePath,
        );
        setState(() {
          _lampiranDrafts.add(
            _LampiranDraft(
              lampiran: LampiranPengumuman(
                dataUrl: isiFile == null
                    ? ''
                    : 'data:$mime;base64,${base64Encode(isiFile)}',
                namaFile: file.name,
                mime: mime,
              ),
              file: picked,
            ),
          );
        });
      }
    } catch (e) {
      if (!mounted) return;
      AppToast.error('Gagal membuka pemilih file: $e');
    }
  }

  String _mimeFromExtension(String ext) {
    switch (ext) {
      case 'pdf':
        return 'application/pdf';
      case 'doc':
        return 'application/msword';
      case 'docx':
        return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
      case 'xls':
        return 'application/vnd.ms-excel';
      case 'xlsx':
        return 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
      case 'png':
        return 'image/png';
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      case 'webp':
        return 'image/webp';
      case 'txt':
        return 'text/plain';
      case 'csv':
        return 'text/csv';
      case 'gif':
        return 'image/gif';
      case 'mp4':
      case 'm4v':
        return 'video/mp4';
      case 'mov':
        return 'video/quicktime';
      case 'webm':
        return 'video/webm';
      case 'mkv':
        return 'video/x-matroska';
      case 'avi':
        return 'video/x-msvideo';
      case '3gp':
        return 'video/3gpp';
      case 'zip':
        return 'application/zip';
      case 'json':
        return 'application/json';
      default:
        return 'application/octet-stream';
    }
  }

  Future<void> _simpanPengumuman() async {
    final String title = _titleController.text.trim();
    final String message = _messageController.text.trim();
    if (title.isEmpty || message.isEmpty) {
      AppToast.warning('Judul dan isi pengumuman wajib diisi!');
      return;
    }
    if (_targetType == 'selected' && _selectedKaryawan.isEmpty) {
      AppToast.warning('Pilih minimal 1 karyawan penerima pengumuman.');
      return;
    }
    if (_targetType == 'division' &&
        (_targetDivisionId == null || _targetDivisionId! <= 0)) {
      AppToast.warning('Pilih divisi target pengumuman.');
      return;
    }

    setState(() => _isLoading = true);

    final Uri endpoint = ApiConfig.uri(
      widget.isEdit ? 'edit_pengumuman.php' : 'tambah_pengumuman.php',
    );
    final List<int> selectedIds = _targetType == 'selected'
        ? _selectedKaryawan.toList()
        : const <int>[];
    final Map<String, dynamic> body = <String, dynamic>{
      'title': title,
      'judul': title,
      'message': message,
      'isi': message,
      'target_mode': _targetType,
      'target_type': _targetType,
      'target_employee_ids': selectedIds,
      'recipient_employee_ids': selectedIds,
      'allow_comments': _allowComments ? 1 : 0,
      if (_targetType == 'division') 'target_division_id': _targetDivisionId,
      if (_targetType == 'division') 'division_id': _targetDivisionId,
    };
    final List<PlatformFile> fileBaru = _lampiranDrafts
        .where((_LampiranDraft d) => d.file != null)
        .map((_LampiranDraft d) => d.file!)
        .toList();
    final List<Map<String, String>> lampiranJson = _lampiranDrafts
        .where((_LampiranDraft d) => d.file == null)
        .map((_LampiranDraft d) => d.lampiran.toJsonMap())
        .toList();
    if (lampiranJson.isNotEmpty) {
      body['attachment'] = jsonEncode(
        lampiranJson.length == 1 ? lampiranJson.first : lampiranJson,
      );
      body['attachments'] = jsonEncode(lampiranJson);
    } else {
      body['attachment'] = '';
      body['attachments'] = '[]';
    }
    if (widget.isEdit) body['id'] = widget.id;

    bool serverBerhasil = false;
    String? pesanError;
    try {
      final String? token = await AppSession.resolveToken();
      final Map<String, dynamic>? decoded = await _kirimPengumuman(
        endpoint: endpoint,
        token: token,
        body: body,
        files: fileBaru,
      );
      if (decoded == null) {
        serverBerhasil = false;
        pesanError = 'Respons server tidak valid.';
      } else {
        final String? statusTeks = decoded['status']?.toString().toLowerCase();
        final bool ditolak =
            decoded['success'] == false ||
            (statusTeks != null &&
                !const <String>[
                  'success',
                  'ok',
                  '1',
                  'true',
                ].contains(statusTeks));
        serverBerhasil = !ditolak;
        if (!serverBerhasil) {
          pesanError =
              decoded['message']?.toString() ??
              decoded['error']?.toString() ??
              'Gagal menyimpan pengumuman.';
        }
      }
    } catch (_) {
      pesanError = 'Gagal terhubung ke server. Periksa koneksi lalu coba lagi.';
    }

    if (!mounted) return;

    if (serverBerhasil) {
      AppToast.success(
        widget.isEdit
            ? 'Pengumuman berhasil diperbarui!'
            : 'Pengumuman berhasil dibuat!',
      );
      Navigator.pop(context, true);
    } else {
      AppToast.error(
        pesanError ??
            (widget.isEdit
                ? 'Gagal memperbarui pengumuman. Coba lagi.'
                : 'Gagal membuat pengumuman. Coba lagi.'),
      );
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    if (mounted) setState(() => _isLoading = false);
  }

  Future<Map<String, dynamic>?> _kirimPengumuman({
    required Uri endpoint,
    required String? token,
    required Map<String, dynamic> body,
    required List<PlatformFile> files,
  }) async {
    late final http.Response response;
    if (files.isEmpty) {
      response = await http
          .post(
            endpoint,
            headers: ApiConfig.authHeaders(token),
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 60));
    } else {
      final http.MultipartRequest request = http.MultipartRequest(
        'POST',
        endpoint,
      )..headers.addAll(ApiConfig.authHeadersMultipart(token));
      body.forEach((String key, dynamic value) {
        request.fields[key] = value is List
            ? jsonEncode(value)
            : value.toString();
      });
      for (final PlatformFile file in files) {
        await EmployeeRequest.attachPlatformFile(
          request,
          file,
          fieldNames: const <String>['file[]'],
        );
      }
      final http.StreamedResponse streamed = await request.send().timeout(
        const Duration(seconds: 120),
      );
      response = await http.Response.fromStream(streamed);
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      try {
        final dynamic decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          decoded['success'] = false;
          decoded['message'] ??=
              'Server mengembalikan HTTP ${response.statusCode}.';
          return decoded;
        }
      } catch (_) {}
      return <String, dynamic>{
        'success': false,
        'message': 'Server mengembalikan HTTP ${response.statusCode}.',
      };
    }
    final dynamic decoded;
    try {
      decoded = jsonDecode(response.body);
    } on FormatException {
      return <String, dynamic>{
        'success': false,
        'message': 'Respons server tidak valid.',
      };
    }
    return decoded is Map<String, dynamic>
        ? decoded
        : <String, dynamic>{'success': true};
  }

  Widget _buildLampiran() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Lampiran (opsional)',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        const Text(
          'Bisa tambah lebih dari satu gambar, video, atau dokumen.',
          style: TextStyle(fontSize: 11.5, color: Colors.grey),
        ),
        const SizedBox(height: 8),
        for (int i = 0; i < _lampiranDrafts.length; i++) ...<Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: LampiranPreview(
                  lampiran: _lampiranDrafts[i].lampiran,
                  height: 140,
                  allowPlayback: true,
                  allowOpen: true,
                ),
              ),
              IconButton(
                onPressed: () => setState(() => _lampiranDrafts.removeAt(i)),
                icon: const Icon(Icons.delete_outline, color: Colors.red),
                tooltip: 'Hapus lampiran',
              ),
            ],
          ),
          const SizedBox(height: 8),
        ],
        OutlinedButton.icon(
          onPressed: _pilihLampiran,
          icon: const Icon(Icons.attach_file_rounded),
          label: Text(
            _lampiranDrafts.isEmpty ? 'Pilih File' : 'Tambah Lampiran',
          ),
        ),
      ],
    );
  }

  List<KaryawanItem> get _filteredKaryawan {
    final String divisi = _filterDivisiController.text.trim().toLowerCase();
    final String departemen = _filterDepartemenController.text
        .trim()
        .toLowerCase();
    final String posisi = _filterPosisiController.text.trim().toLowerCase();
    final String jabatan = _filterJabatanController.text.trim().toLowerCase();
    final String nama = _filterNamaController.text.trim().toLowerCase();
    return _karyawan.where((KaryawanItem item) {
      if (divisi.isNotEmpty && !item.divisi.toLowerCase().contains(divisi)) {
        return false;
      }
      if (departemen.isNotEmpty &&
          !item.departemen.toLowerCase().contains(departemen)) {
        return false;
      }
      if (posisi.isNotEmpty && !item.posisi.toLowerCase().contains(posisi)) {
        return false;
      }
      if (jabatan.isNotEmpty && !item.jabatan.toLowerCase().contains(jabatan)) {
        return false;
      }
      if (nama.isNotEmpty &&
          !item.namaLengkap.toLowerCase().contains(nama) &&
          !item.username.toLowerCase().contains(nama)) {
        return false;
      }
      return true;
    }).toList();
  }

  bool get _semuaHasilFilterTerpilih {
    final List<KaryawanItem> tampil = _filteredKaryawan;
    return tampil.isNotEmpty &&
        tampil.every((KaryawanItem e) => _selectedKaryawan.contains(e.id));
  }

  void _togglePilihSemuaHasilFilter() {
    setState(() {
      final List<int> idsHasil = _filteredKaryawan
          .map((KaryawanItem e) => e.id)
          .toList();
      if (_semuaHasilFilterTerpilih) {
        _selectedKaryawan.removeWhere((int id) => idsHasil.contains(id));
      } else {
        _selectedKaryawan.addAll(idsHasil);
      }
    });
  }

  Widget _buildTargetPenerima() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const Text(
          'Penerima Pengumuman (wajib)',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        SegmentedButton<String>(
          segments: const <ButtonSegment<String>>[
            ButtonSegment<String>(value: 'all', label: Text('Semua Karyawan')),
            ButtonSegment<String>(
              value: 'division',
              label: Text('Divisi Tertentu'),
            ),
            ButtonSegment<String>(
              value: 'selected',
              label: Text('Karyawan Tertentu'),
            ),
          ],
          selected: <String>{_targetType},
          onSelectionChanged: (Set<String> value) {
            setState(() => _targetType = value.first);
          },
        ),
        if (_targetType == 'division') ...<Widget>[
          const SizedBox(height: 12),
          DropdownButtonFormField<int>(
            initialValue: _targetDivisionId,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Pilih Divisi Target'),
            items: _divisiOptions
                .map(
                  (_DivisionOption d) =>
                      DropdownMenuItem<int>(value: d.id, child: Text(d.name)),
                )
                .toList(),
            onChanged: (int? v) => setState(() => _targetDivisionId = v),
          ),
          const SizedBox(height: 8),
          Builder(
            builder: (BuildContext context) {
              final _DivisionOption? selected = _divisiOptions
                  .where((_DivisionOption d) => d.id == _targetDivisionId)
                  .cast<_DivisionOption?>()
                  .firstWhere((_) => true, orElse: () => null);
              if (selected == null) {
                return const Text(
                  'Pilih divisi untuk melihat departemen anggota.',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                );
              }
              final Set<String> depts = _karyawan
                  .where(
                    (KaryawanItem k) =>
                        k.divisi.trim().toLowerCase() ==
                        selected.name.toLowerCase(),
                  )
                  .map((KaryawanItem k) => k.departemen.trim())
                  .where((String d) => d.isNotEmpty)
                  .toSet();
              return Text(
                depts.isEmpty
                    ? 'Divisi ${selected.name}: seluruh user di divisi ini akan menerima pengumuman.'
                    : 'Divisi ${selected.name} • ${depts.length} departemen: ${depts.join(', ')}. Seluruh user di divisi ini akan menerima.',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              );
            },
          ),
        ],
        if (_targetType == 'selected') ...<Widget>[
          const SizedBox(height: 12),
          TextField(
            controller: _filterDivisiController,
            decoration: const InputDecoration(labelText: 'Filter Divisi'),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _filterDepartemenController,
            decoration: const InputDecoration(labelText: 'Filter Departemen'),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _filterPosisiController,
            decoration: const InputDecoration(labelText: 'Filter Nama Posisi'),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _filterJabatanController,
            decoration: const InputDecoration(labelText: 'Filter Jabatan'),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _filterNamaController,
            decoration: const InputDecoration(labelText: 'Cari Nama'),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 8),
          if (_semuaHasilFilterTerpilih)
            FilledButton.icon(
              onPressed: _togglePilihSemuaHasilFilter,
              icon: const Icon(Icons.deselect_rounded, size: 18),
              label: const Text('Batalkan Pilih Semua'),
            )
          else
            OutlinedButton.icon(
              onPressed: _togglePilihSemuaHasilFilter,
              icon: const Icon(Icons.select_all_rounded, size: 18),
              label: const Text('Pilih Semua Hasil Filter'),
            ),
          const SizedBox(height: 8),
          ..._filteredKaryawan.map((KaryawanItem item) {
            return CheckboxListTile(
              value: _selectedKaryawan.contains(item.id),
              title: Text(
                item.namaLengkap.isEmpty ? item.username : item.namaLengkap,
              ),
              subtitle: Text(item.jabatanTampil),
              onChanged: (bool? v) {
                setState(() {
                  if (v == true) {
                    _selectedKaryawan.add(item.id);
                  } else {
                    _selectedKaryawan.remove(item.id);
                  }
                });
              },
            );
          }),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: GlassAppBar(
        title: Text(widget.isEdit ? 'Edit Pengumuman' : 'Buat Pengumuman'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            AppTextField(
              label: 'Judul Pengumuman',
              hint: 'Contoh: Libur Nasional',
              controller: _titleController,
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.07),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.info_outline_rounded,
                    size: 17,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      (widget.nomorAwal ?? '').trim().isEmpty
                          ? 'Nomor pengumuman digenerate otomatis oleh sistem.'
                          : 'Nomor pengumuman digenerate otomatis oleh sistem: ${widget.nomorAwal}',
                      style: const TextStyle(
                        fontSize: 12,
                        height: 1.35,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            AppTextField(
              label: 'Isi Pengumuman',
              hint: 'Tulis pesan lengkap di sini...',
              controller: _messageController,
              maxLines: 5,
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.field,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Material(
                color: Colors.transparent,
                child: SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _allowComments,
                  onChanged: (bool value) =>
                      setState(() => _allowComments = value),
                  title: const Text(
                    'Izinkan Komentar',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  subtitle: const Text(
                    'Karyawan dapat berkomentar pada pengumuman ini.',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            _buildTargetPenerima(),
            const SizedBox(height: 16),
            _buildLampiran(),
            const SizedBox(height: 32),
            PrimaryButton(
              label: widget.isEdit ? 'Simpan Perubahan' : 'Simpan Pengumuman',
              icon: Icons.send_rounded,
              isLoading: _isLoading,
              onPressed: _simpanPengumuman,
            ),
          ],
        ),
      ),
    );
  }
}
