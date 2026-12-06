import 'package:flutter/material.dart';

import '../models/company_regulation.dart';
import '../models/lampiran_pengumuman.dart';
import '../theme/app_theme.dart';
import '../widgets/glass_app_bar.dart';
import '../widgets/lampiran_preview.dart';

class DetailCompanyRegulationScreen extends StatelessWidget {
  const DetailCompanyRegulationScreen({super.key, required this.doc});

  final Map<String, dynamic> doc;

  @override
  Widget build(BuildContext context) {
    final CompanyRegulationDoc data = CompanyRegulationDoc(doc);
    final List<LampiranPengumuman> lampiran = data.lampiran;

    return Scaffold(
      appBar: const GlassAppBar(title: Text('Detail Regulasi')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(MediaQuery.sizeOf(context).width < 420 ? 14 : 20, 16, MediaQuery.sizeOf(context).width < 420 ? 14 : 20, 40),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 860),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 420 ? 16 : 22),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: AppColors.border),
                      boxShadow: <BoxShadow>[
                        BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 18, offset: const Offset(0, 8)),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: AppColors.textPrimary,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Icon(Icons.gavel_rounded, color: Colors.white, size: 22),
                            ),
                            const SizedBox(width: 12),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    'DOKUMEN REGULASI PERUSAHAAN',
                                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.6, color: AppColors.textSecondary),
                                  ),
                                  SizedBox(height: 4),
                                  Text(
                                    'Portal Kepatuhan & Kebijakan',
                                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Text(
                          data.nomor.toUpperCase(),
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.4, color: AppColors.textSecondary),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          data.judul,
                          style: TextStyle(fontSize: MediaQuery.sizeOf(context).width < 420 ? 22 : 28, fontWeight: FontWeight.w800, height: 1.25, letterSpacing: -0.6, color: AppColors.textPrimary),
                        ),
                        const SizedBox(height: 18),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: <Widget>[
                            _MetaPill(icon: Icons.apartment_outlined, label: 'Divisi', value: data.divisiLabel),
                            _MetaPill(icon: Icons.event_outlined, label: 'Tanggal', value: data.tanggal),
                            if (data.kategori.trim().isNotEmpty && data.kategori != '-')
                              _MetaPill(icon: Icons.bookmark_outline_rounded, label: 'Kategori', value: data.kategori),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: const <Widget>[
                            Icon(Icons.subject_rounded, size: 18, color: AppColors.textPrimary),
                            SizedBox(width: 8),
                            Text(
                              'ISI DOKUMEN',
                              style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 1.4, color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        const Divider(height: 1, color: AppColors.border),
                        const SizedBox(height: 18),
                        if (data.deskripsi.isNotEmpty)
                          SelectableText(
                            data.deskripsi,
                            style: const TextStyle(fontSize: 14.5, height: 1.9, color: AppColors.textPrimary),
                          )
                        else
                          const Text(
                            'Isi dokumen belum tersedia.',
                            style: TextStyle(fontSize: 13.5, height: 1.7, color: AppColors.textSecondary),
                          ),
                      ],
                    ),
                  ),
                  if (lampiran.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 16),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            lampiran.length > 1 ? 'LAMPIRAN DOKUMEN (${lampiran.length})' : 'LAMPIRAN DOKUMEN',
                            style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 1.4, color: AppColors.textSecondary),
                          ),
                          const SizedBox(height: 14),
                          for (int i = 0; i < lampiran.length; i++) ...<Widget>[
                            if (i > 0) const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: LampiranPreview(
                                lampiran: lampiran[i],
                                allowPlayback: true,
                                allowOpen: true,
                                showShare: true,
                                showDownload: true,
                                shareText: data.judul,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 160),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 16, color: AppColors.textSecondary),
          const SizedBox(width: 10),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(label, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
                const SizedBox(height: 2),
                Text(value, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
