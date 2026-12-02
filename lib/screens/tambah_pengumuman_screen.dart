import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../widgets/glass_app_bar.dart';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import '../services/app_session.dart';
import '../services/karyawan_service.dart';
import '../models/lampiran_pengumuman.dart';
import '../theme/app_theme.dart';
import '../widgets/app_toast.dart';
import '../widgets/app_text_field.dart';
import '../widgets/lampiran_preview.dart';
import '../widgets/primary_button.dart';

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
    this.targetEmployeeIdsAwal,
  });

  final int? id;
  final String? judulAwal;
  final String? isiAwal;
  final String? lampiranAwal;
  final String? namaLampiranAwal;
  final String? nomorAwal;
  final String? targetModeAwal;
  final List<int>? targetEmployeeIdsAwal;

  bool get isEdit => id != null;

  @override
  State<TambahPengumumanScreen> createState() => _TambahPengumumanScreenState();
}

class _TambahPengumumanScreenState extends State<TambahPengumumanScreen> {
  late final TextEditingController _titleController;
  late final TextEditingController _messageController;
  LampiranPengumuman? _lampiran;
  bool _isLoading = false;
  bool _targetSemua = true;
  List<KaryawanItem> _karyawan = const <KaryawanItem>[];
  final Set<int> _selectedKaryawan = <int>{};
  final TextEditingController _filterDivisiController = TextEditingController();
  final TextEditingController _filterDepartemenController = TextEditingController();
  final TextEditingController _filterPosisiController = TextEditingController();
  final TextEditingController _filterJabatanController = TextEditingController();
  final TextEditingController _filterNamaController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.judulAwal ?? '');
    _messageController = TextEditingController(text: widget.isiAwal ?? '');
    _lampiran = LampiranPengumuman.fromJsonValue(
      widget.lampiranAwal,
      namaFileFallback: widget.namaLampiranAwal,
    );
    _targetSemua = (widget.targetModeAwal ?? 'all') != 'selected';
    _selectedKaryawan.addAll(widget.targetEmployeeIdsAwal ?? const <int>[]);
    _fetchKaryawan();
  }

  Future<void> _fetchKaryawan() async {
    try {
      final List<KaryawanItem> hasil = await KaryawanService.fetchAll();
      if (!mounted) return;
      setState(() => _karyawan = hasil);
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
        withData: true,
      );
      if (!mounted || result == null || result.files.isEmpty) return;
      final PlatformFile file = result.files.single;
      List<int>? bytes = file.bytes;
      if (bytes == null && file.path != null && file.path!.isNotEmpty) {
        try {
          bytes = await File(file.path!).readAsBytes();
        } catch (_) {
          bytes = null;
        }
      }
      if (bytes == null) {
        AppToast.error('Gagal membaca file yang dipilih.');
        return;
      }
      final List<int> isiFile = bytes;

      final String ext = (file.extension ?? '').toLowerCase();
      final String mime = _mimeFromExtension(ext);
      setState(() {
        _lampiran = LampiranPengumuman(
          dataUrl: 'data:$mime;base64,${base64Encode(isiFile)}',
          namaFile: file.name,
          mime: mime,
        );
      });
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
    if (!_targetSemua && _selectedKaryawan.isEmpty) {
      AppToast.warning('Pilih minimal 1 karyawan penerima pengumuman.');
      return;
    }

    setState(() => _isLoading = true);

    final Uri endpoint = ApiConfig.uri(
      widget.isEdit ? 'edit_pengumuman.php' : 'tambah_pengumuman.php',
    );
    final List<int> selectedIds =
        _targetSemua ? const <int>[] : _selectedKaryawan.toList();
    final String targetType = _targetSemua ? 'all' : 'selected';
    final Map<String, dynamic> body = <String, dynamic>{
      'title': title,
      'judul': title,
      'message': message,
      'isi': message,
      'target_mode': targetType,
      'target_type': targetType,
      'target_employee_ids': selectedIds,
      'recipient_employee_ids': selectedIds,
    };
    if (_lampiran != null) body['attachment'] = _lampiran!.toJsonValue();
    if (widget.isEdit) body['id'] = widget.id;

    bool serverBerhasil = false;
    String? pesanError;
    try {
      final String? token = await AppSession.resolveToken();

      final response = await http
          .post(
            endpoint,
            headers: ApiConfig.authHeaders(token),
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 30));

      final bool httpBerhasil =
          response.statusCode >= 200 && response.statusCode < 300;
      Map<String, dynamic>? decoded;
      try {
        final dynamic hasilDecode = jsonDecode(response.body);
        if (hasilDecode is Map<String, dynamic>) decoded = hasilDecode;
      } on FormatException {
        decoded = null;
      }

      final String? statusTeks = decoded?['status']?.toString().toLowerCase();
      final bool ditolak = decoded?['success'] == false ||
          (statusTeks != null &&
              !const <String>['success', 'ok', '1', 'true'].contains(statusTeks));
      serverBerhasil = httpBerhasil && !ditolak;
      if (!serverBerhasil) {
        pesanError = decoded?['message']?.toString() ??
            decoded?['error']?.toString() ??
            'Server mengembalikan HTTP ${response.statusCode}.';
      }
    } catch (e) {
      pesanError = 'Gagal terhubung ke server: $e';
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
          'Bisa berupa gambar, video, atau file lain.',
          style: TextStyle(fontSize: 11.5, color: Colors.grey),
        ),
        const SizedBox(height: 8),
        if (_lampiran != null)
          LampiranPreview(
            lampiran: _lampiran!,
            height: 150,
            allowPlayback: true,
          ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _pilihLampiran,
                icon: const Icon(Icons.attach_file_rounded),
                label: Text(_lampiran == null ? 'Pilih File' : 'Ganti File'),
              ),
            ),
            if (_lampiran != null)
              IconButton(
                onPressed: () => setState(() => _lampiran = null),
                icon: const Icon(Icons.delete_outline, color: Colors.red),
                tooltip: 'Hapus lampiran',
              ),
          ],
        ),
      ],
    );
  }


  List<KaryawanItem> get _filteredKaryawan {
    final String divisi = _filterDivisiController.text.trim().toLowerCase();
    final String departemen = _filterDepartemenController.text.trim().toLowerCase();
    final String posisi = _filterPosisiController.text.trim().toLowerCase();
    final String jabatan = _filterJabatanController.text.trim().toLowerCase();
    final String nama = _filterNamaController.text.trim().toLowerCase();
    return _karyawan.where((KaryawanItem item) {
      if (divisi.isNotEmpty && !item.divisi.toLowerCase().contains(divisi)) return false;
      if (departemen.isNotEmpty && !item.departemen.toLowerCase().contains(departemen)) return false;
      if (posisi.isNotEmpty && !item.posisi.toLowerCase().contains(posisi)) return false;
      if (jabatan.isNotEmpty && !item.jabatan.toLowerCase().contains(jabatan)) return false;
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
      final List<int> idsHasil =
          _filteredKaryawan.map((KaryawanItem e) => e.id).toList();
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
        SegmentedButton<bool>(
          segments: const <ButtonSegment<bool>>[
            ButtonSegment<bool>(value: true, label: Text('Semua Karyawan')),
            ButtonSegment<bool>(value: false, label: Text('Pilih Karyawan Tertentu')),
          ],
          selected: <bool>{_targetSemua},
          onSelectionChanged: (Set<bool> value) {
            setState(() => _targetSemua = value.first);
          },
        ),
        if (!_targetSemua) ...<Widget>[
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
              title: Text(item.namaLengkap.isEmpty ? item.username : item.namaLengkap),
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
