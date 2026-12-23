import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import '../models/company_regulation.dart';
import '../models/lampiran_pengumuman.dart';
import '../screens/company_regulation_screen.dart';
import '../screens/detail_company_regulation_screen.dart';
import '../services/app_session.dart';
import '../theme/app_theme.dart';
import 'badge_dot.dart';

/// Daftar dokumen Company Regulation bergaya file, dipakai di halaman Absen.
class CompanyRegulationFiles extends StatefulWidget {
  const CompanyRegulationFiles({
    super.key,
    this.client,
    this.maxItems = 3,
  });

  final http.Client? client;
  final int maxItems;

  @override
  State<CompanyRegulationFiles> createState() => _CompanyRegulationFilesState();
}

class _CompanyRegulationFilesState extends State<CompanyRegulationFiles> {
  List<CompanyRegulationDoc> _docs = const <CompanyRegulationDoc>[];
  bool _isLoading = true;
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
    final http.Client client = widget.client ?? http.Client();
    try {
      final String? token = await AppSession.resolveToken();
      final http.Response response = await client
          .get(
            ApiConfig.uri('company_regulations.php'),
            headers: ApiConfig.authHeaders(token),
          )
          .timeout(const Duration(seconds: 20));
      if (!mounted) return;
      if (response.statusCode != 200) {
        setState(() {
          _error = 'Gagal memuat regulasi perusahaan.';
          _isLoading = false;
        });
        return;
      }
      final dynamic decoded = jsonDecode(response.body);
      dynamic raw = decoded;
      if (decoded is Map<String, dynamic>) {
        raw = decoded['data'] ?? decoded['documents'] ?? decoded['result'];
      }
      final List<CompanyRegulationDoc> docs = <CompanyRegulationDoc>[];
      if (raw is List) {
        for (final dynamic item in raw) {
          if (item is Map) {
            docs.add(CompanyRegulationDoc(Map<String, dynamic>.from(item)));
          }
        }
      }
      setState(() {
        _docs = docs;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Gagal terhubung ke server.';
        _isLoading = false;
      });
    } finally {
      if (widget.client == null) client.close();
    }
  }

  void _bukaSemua() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const CompanyRegulationScreen()),
    );
  }

  ({IconData icon, Color color}) _jenisFile(LampiranPengumuman? lampiran) {
    final String mime = lampiran?.mime.toLowerCase() ?? '';
    final String ext = lampiran?.ekstensi.toLowerCase() ?? '';
    if (mime.contains('pdf') || ext == 'pdf') {
      return (icon: Icons.picture_as_pdf_rounded, color: AppColors.danger);
    }
    if (mime.startsWith('image/') ||
        const <String>['jpg', 'jpeg', 'png', 'webp'].contains(ext)) {
      return (icon: Icons.image_rounded, color: AppColors.blue);
    }
    if (mime.contains('sheet') || ext == 'xls' || ext == 'xlsx' || ext == 'csv') {
      return (icon: Icons.table_chart_rounded, color: AppColors.success);
    }
    return (icon: Icons.description_rounded, color: AppColors.primary);
  }

  String _labelFile(LampiranPengumuman? lampiran) {
    final String ext = lampiran?.ekstensi.trim().toUpperCase() ?? '';
    return ext.isEmpty ? 'DOC' : ext;
  }

  Widget _fileTile(CompanyRegulationDoc doc) {
    final LampiranPengumuman? lampiran =
        doc.lampiran.isNotEmpty ? doc.lampiran.first : null;
    final ({IconData icon, Color color}) jenis = _jenisFile(lampiran);
    final String label = _labelFile(lampiran);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => Navigator.of(context).push<void>(
            MaterialPageRoute<void>(
              builder: (_) => DetailCompanyRegulationScreen(doc: doc.raw),
            ),
          ),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: <Widget>[
                Container(
                  width: 42,
                  height: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: jenis.color.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(jenis.icon, color: jenis.color, size: 21),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        doc.judul,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${doc.nomor} • ${doc.tanggal}',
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
                const SizedBox(width: 6),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: jenis.color.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 8.5,
                      fontWeight: FontWeight.w800,
                      color: jenis.color,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _isi() {
    if (_isLoading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      );
    }
    if (_error != null) {
      return Row(
        children: <Widget>[
          Expanded(
            child: Text(
              _error!,
              style: const TextStyle(fontSize: 11.5, color: AppColors.danger),
            ),
          ),
          TextButton(onPressed: _fetch, child: const Text('Coba lagi')),
        ],
      );
    }
    if (_docs.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Text(
          'Belum ada dokumen regulasi.',
          style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
        ),
      );
    }
    final List<CompanyRegulationDoc> tampil =
        _docs.take(widget.maxItems).toList();
    return Column(
      children: <Widget>[
        for (final CompanyRegulationDoc doc in tampil) _fileTile(doc),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            const BadgeDot(
              fitur: 'regulasi',
              child: Icon(
                Icons.folder_copy_outlined,
                size: 18,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                'Company Regulation',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            TextButton(
              onPressed: _bukaSemua,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(0, 32),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: const Text(
                'Lihat semua',
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        _isi(),
      ],
    );
  }
}
