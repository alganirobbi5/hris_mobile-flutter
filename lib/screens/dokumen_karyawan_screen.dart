import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../services/employee_document_service.dart';
import '../theme/app_theme.dart';
import '../widgets/glass_app_bar.dart';
import '../widgets/lampiran_preview.dart';
import '../widgets/section_card.dart';

/// Halaman HR untuk melihat dokumen pribadi seluruh karyawan (hanya baca).
class DokumenKaryawanScreen extends StatefulWidget {
  const DokumenKaryawanScreen({super.key, this.client});

  /// Klien HTTP opsional untuk pengujian.
  final http.Client? client;

  @override
  State<DokumenKaryawanScreen> createState() => _DokumenKaryawanScreenState();
}

class _DokumenKaryawanScreenState extends State<DokumenKaryawanScreen> {
  final TextEditingController _cariController = TextEditingController();
  List<EmployeeDocument> _docs = const <EmployeeDocument>[];
  String _cari = '';
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  @override
  void dispose() {
    _cariController.dispose();
    super.dispose();
  }

  Future<void> _fetch() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final List<EmployeeDocument> docs = await EmployeeDocumentService.fetch(
        semua: true,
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
        _error = 'Gagal memuat dokumen karyawan.';
        _isLoading = false;
      });
    }
  }

  List<EmployeeDocument> get _terfilter {
    final String query = _cari.trim().toLowerCase();
    if (query.isEmpty) return _docs;
    return _docs.where((EmployeeDocument doc) {
      return doc.namaKaryawan.toLowerCase().contains(query) ||
          doc.namaTampil.toLowerCase().contains(query) ||
          doc.employeeUsername.toLowerCase().contains(query) ||
          doc.employeeNik.toLowerCase().contains(query);
    }).toList();
  }

  Map<int, List<EmployeeDocument>> _grupPerKaryawan(
    List<EmployeeDocument> docs,
  ) {
    final Map<int, List<EmployeeDocument>> groups =
        <int, List<EmployeeDocument>>{};
    for (final EmployeeDocument doc in docs) {
      groups.putIfAbsent(doc.employeeId, () => <EmployeeDocument>[]).add(doc);
    }
    final List<int> keys = groups.keys.toList()
      ..sort((int a, int b) {
        final String namaA = groups[a]!.first.namaKaryawan.toLowerCase();
        final String namaB = groups[b]!.first.namaKaryawan.toLowerCase();
        return namaA.compareTo(namaB);
      });
    return <int, List<EmployeeDocument>>{
      for (final int key in keys) key: groups[key]!,
    };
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
    final String ukuran = _ukuran(doc.size);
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
            padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
            child: Row(
              children: <Widget>[
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    _icon(doc.ekstensi),
                    size: 18,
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
                          if (ukuran.isNotEmpty) ukuran,
                          if (doc.createdAt.isNotEmpty) doc.createdAt,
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
                const Icon(
                  Icons.visibility_outlined,
                  size: 17,
                  color: AppColors.textSecondary,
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
    final List<EmployeeDocument> tampil = _terfilter;
    final Map<int, List<EmployeeDocument>> groups = _grupPerKaryawan(tampil);
    return Scaffold(
      appBar: const GlassAppBar(title: Text('Dokumen Karyawan')),
      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          onRefresh: _fetch,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
            children: <Widget>[
              const Text(
                'Lihat dokumen pribadi (CV, ijazah, sertifikat, dll) dari seluruh karyawan. '
                'HR hanya dapat membuka dan melihat, tidak mengunggah atau mengubah.',
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.4,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _cariController,
                onChanged: (String value) => setState(() => _cari = value),
                decoration: InputDecoration(
                  hintText: 'Cari nama karyawan atau nama file...',
                  prefixIcon: const Icon(Icons.search_rounded, size: 20),
                  suffixIcon: _cari.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Bersihkan pencarian',
                          onPressed: () {
                            _cariController.clear();
                            setState(() => _cari = '');
                          },
                          icon: const Icon(Icons.close_rounded),
                        ),
                  filled: true,
                  fillColor: AppColors.field,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (_isLoading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                )
              else if (_error != null)
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        _error!,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.danger,
                        ),
                      ),
                    ),
                    TextButton(onPressed: _fetch, child: const Text('Coba lagi')),
                  ],
                )
              else if (tampil.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    _docs.isEmpty
                        ? 'Belum ada dokumen pribadi karyawan.'
                        : 'Dokumen tidak ditemukan.',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                )
              else
                for (final MapEntry<int, List<EmployeeDocument>> entry
                    in groups.entries)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: SectionCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              const Icon(
                                Icons.badge_outlined,
                                size: 18,
                                color: AppColors.primary,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  entry.value.first.namaKaryawan,
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.primary.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  '${entry.value.length}',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          for (final EmployeeDocument doc in entry.value)
                            _item(doc),
                        ],
                      ),
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}
