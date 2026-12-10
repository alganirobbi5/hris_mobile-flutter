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
    final bool compact = MediaQuery.sizeOf(context).width < 420;
    final double hPad = compact ? 14 : 24;

    return Scaffold(
      appBar: const GlassAppBar(title: Text('Detail Regulasi')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(hPad, 8, hPad, 40),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 860),
              child: Container(
                width: double.infinity,
                padding: EdgeInsets.all(compact ? 18 : 26),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.border),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: AppColors.textPrimary.withValues(alpha: 0.05),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text(
                      'DOKUMEN REGULASI PERUSAHAAN',
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 2.2,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'ARSIP RESMI • PORTAL KEPATUHAN',
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 1.6,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      width: 46,
                      height: 3,
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Divider(height: 1, color: AppColors.border),
                    const SizedBox(height: 22),
                    Text(
                      data.nomor.toUpperCase(),
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 2,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      data.judul,
                      style: TextStyle(
                        fontSize: compact ? 23 : 30,
                        fontWeight: FontWeight.w800,
                        height: 1.2,
                        letterSpacing: -0.7,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 22),
                    _metaRow('Divisi', data.divisiLabel),
                    _metaRow('Tanggal', data.tanggal),
                    if (data.kategori.trim().isNotEmpty && data.kategori != '-')
                      _metaRow('Kategori', data.kategori),
                    const SizedBox(height: 6),
                    const Divider(height: 1, color: AppColors.border),
                    const SizedBox(height: 26),
                    const Text(
                      'ISI DOKUMEN',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 2,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Divider(height: 1, color: AppColors.border),
                    const SizedBox(height: 18),
                    if (data.deskripsi.isNotEmpty)
                      SelectableText(
                        data.deskripsi,
                        style: const TextStyle(
                          fontSize: 14.5,
                          height: 1.9,
                          color: AppColors.textPrimary,
                        ),
                      )
                    else
                      const Text(
                        'Isi dokumen belum tersedia.',
                        style: TextStyle(
                          fontSize: 13.5,
                          height: 1.7,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    if (lampiran.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 30),
                      Text(
                        lampiran.length > 1
                            ? 'LAMPIRAN DOKUMEN (${lampiran.length})'
                            : 'LAMPIRAN DOKUMEN',
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 2,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      const Divider(height: 1, color: AppColors.border),
                      const SizedBox(height: 14),
                      for (int i = 0; i < lampiran.length; i++) ...<Widget>[
                        if (i > 0) const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.field,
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
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _metaRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 86,
            child: Text(
              label.toUpperCase(),
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.2,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                height: 1.4,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
