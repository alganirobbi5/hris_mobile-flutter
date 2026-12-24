import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../services/employee_document_service.dart';
import '../theme/app_theme.dart';
import 'app_toast.dart';
import 'lampiran_preview.dart';
import 'section_card.dart';

/// Daftar dan unggah dokumen pribadi karyawan (CV, ijazah, sertifikat, dll).
class PersonalDocumentsCard extends StatefulWidget {
  const PersonalDocumentsCard({
    super.key,
    this.employeeId,
    this.readOnly = false,
    this.client,
  });

  /// null berarti dokumen milik akun yang sedang login.
  final int? employeeId;

  /// true menyembunyikan unggah & hapus (mode hanya baca untuk HR).
  final bool readOnly;

  /// Klien HTTP opsional untuk pengujian.
  final http.Client? client;

  @override
  State<PersonalDocumentsCard> createState() => _PersonalDocumentsCardState();
}

class _PersonalDocumentsCardState extends State<PersonalDocumentsCard> {
  static const List<String> _ekstensi = <String>[
    'pdf',
    'doc',
    'docx',
    'xls',
    'xlsx',
    'ppt',
    'pptx',
    'txt',
    'jpg',
    'jpeg',
    'png',
    'webp',
  ];

  List<EmployeeDocument> _docs = const <EmployeeDocument>[];
  bool _isLoading = true;
  bool _isUploading = false;
  int? _deletingId;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  Future<void> _fetch() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final List<EmployeeDocument> docs = await EmployeeDocumentService.fetch(
        employeeId: widget.employeeId,
        client: widget.client,
      );
      if (!mounted) return;
      setState(() {
        _docs = docs;
        _isLoading = false;
      });
    } on EmployeeDocumentException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Gagal memuat dokumen pribadi.';
        _isLoading = false;
      });
    }
  }

  Future<void> _unggah() async {
    if (widget.readOnly || _isUploading) return;
    final FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: _ekstensi,
      withData: true,
    );
    if (result == null || result.files.isEmpty) return;
    final PlatformFile file = result.files.first;
    setState(() => _isUploading = true);
    try {
      await EmployeeDocumentService.upload(
        file: file,
        employeeId: widget.employeeId,
        judul: file.name,
        client: widget.client,
      );
      await _fetch();
      if (mounted) AppToast.success('Dokumen berhasil diunggah.');
    } on EmployeeDocumentException catch (e) {
      if (mounted) AppToast.error(e.message);
    } catch (_) {
      if (mounted) AppToast.error('Gagal mengunggah dokumen.');
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  Future<void> _hapus(EmployeeDocument doc) async {
    if (widget.readOnly) return;
    final bool? yakin = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Hapus Dokumen?'),
        content: Text('"${doc.namaTampil}" akan dihapus dari data pribadi.'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (yakin != true) return;
    setState(() => _deletingId = doc.id);
    try {
      await EmployeeDocumentService.delete(doc.id, client: widget.client);
      await _fetch();
      if (mounted) AppToast.success('Dokumen dihapus.');
    } on EmployeeDocumentException catch (e) {
      if (mounted) AppToast.error(e.message);
    } catch (_) {
      if (mounted) AppToast.error('Gagal menghapus dokumen.');
    } finally {
      if (mounted) setState(() => _deletingId = null);
    }
  }

  IconData _icon(String ext) {
    switch (ext) {
      case 'pdf':
        return Icons.picture_as_pdf_rounded;
      case 'doc':
      case 'docx':
        return Icons.description_rounded;
      case 'xls':
      case 'xlsx':
        return Icons.table_chart_rounded;
      case 'ppt':
      case 'pptx':
        return Icons.slideshow_rounded;
      case 'jpg':
      case 'jpeg':
      case 'png':
      case 'webp':
        return Icons.image_rounded;
      case 'txt':
        return Icons.article_rounded;
      default:
        return Icons.insert_drive_file_rounded;
    }
  }

  String _ukuran(int bytes) {
    if (bytes <= 0) return '';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  Widget _item(EmployeeDocument doc) {
    final bool dihapus = _deletingId == doc.id;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: AppColors.field,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => LampiranViewer.buka(
            context,
            sumber: doc.url,
            namaFile: doc.fileName,
            mime: doc.mime,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
            child: Row(
              children: <Widget>[
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    _icon(doc.ekstensi),
                    size: 19,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        doc.namaTampil,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        <String>[
                          if (doc.kategori.isNotEmpty) doc.kategori,
                          if (_ukuran(doc.size).isNotEmpty) _ukuran(doc.size),
                        ].join(' • '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 10.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (widget.readOnly)
                  const Icon(
                    Icons.visibility_outlined,
                    size: 17,
                    color: AppColors.textSecondary,
                  )
                else if (dihapus)
                  const Padding(
                    padding: EdgeInsets.all(10),
                    child: SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                else
                  IconButton(
                    tooltip: 'Hapus dokumen',
                    onPressed: () => _hapus(doc),
                    icon: const Icon(Icons.delete_outline_rounded, size: 18),
                    color: AppColors.danger,
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(
                Icons.folder_shared_outlined,
                size: 19,
                color: AppColors.primary,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Dokumen Pribadi',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              if (_docs.isNotEmpty)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${_docs.length}',
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            widget.readOnly
                ? 'Dokumen pribadi karyawan. HR hanya dapat melihat, tidak mengubah.'
                : 'Simpan CV, ijazah, sertifikat, dan dokumen pribadi lain. Dapat dilihat HR.',
            style: const TextStyle(
              fontSize: 11,
              height: 1.35,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 10),
          if (_isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            )
          else if (_error != null)
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    _error!,
                    style:
                        const TextStyle(fontSize: 11.5, color: AppColors.danger),
                  ),
                ),
                TextButton(onPressed: _fetch, child: const Text('Coba lagi')),
              ],
            )
          else if (_docs.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 6),
              child: Text(
                'Belum ada dokumen pribadi diunggah.',
                style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
              ),
            )
          else
            for (final EmployeeDocument doc in _docs) _item(doc),
          if (!widget.readOnly) ...<Widget>[
            const SizedBox(height: 4),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _isUploading ? null : _unggah,
                icon: _isUploading
                    ? const SizedBox(
                        width: 15,
                        height: 15,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.upload_file_rounded, size: 18),
                label: Text(
                  _isUploading ? 'Mengunggah...' : 'Unggah Dokumen',
                ),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(44),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
