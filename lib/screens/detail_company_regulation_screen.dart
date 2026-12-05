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
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Text(
                    'REGULASI',
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 2,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    data.nomor.toUpperCase(),
                    style: const TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              const Divider(
                height: 1,
                thickness: 2,
                color: AppColors.textPrimary,
              ),
              const SizedBox(height: 18),
              Text(
                data.judul,
                style: const TextStyle(
                  fontSize: 25,
                  fontWeight: FontWeight.w800,
                  height: 1.25,
                  letterSpacing: -0.6,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: <Widget>[
                  const Icon(Icons.apartment_outlined, size: 18, color: AppColors.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          data.divisiLabel,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          data.tanggal,
                          style: const TextStyle(
                            fontSize: 10,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              const Divider(height: 1, color: AppColors.border),
              const SizedBox(height: 20),
              if (data.deskripsi.isNotEmpty)
                Text(
                  data.deskripsi,
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.75,
                    color: AppColors.textPrimary,
                  ),
                ),
              if (lampiran.isNotEmpty) ...<Widget>[
                const SizedBox(height: 24),
                const Divider(height: 1, color: AppColors.border),
                const SizedBox(height: 16),
                Text(
                  lampiran.length > 1
                      ? 'LAMPIRAN (${lampiran.length})'
                      : 'LAMPIRAN',
                  style: const TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.6,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                for (int i = 0; i < lampiran.length; i++) ...<Widget>[
                  if (i > 0) const SizedBox(height: 12),
                  LampiranPreview(
                    lampiran: lampiran[i],
                    allowPlayback: true,
                    allowOpen: true,
                    showShare: true,
                    showDownload: true,
                    shareText: data.judul,
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }


}
