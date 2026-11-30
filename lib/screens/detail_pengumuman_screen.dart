import 'package:flutter/material.dart';

import '../widgets/glass_app_bar.dart';
import 'package:intl/intl.dart';

import '../models/lampiran_pengumuman.dart';
import '../theme/app_theme.dart';
import '../widgets/lampiran_preview.dart';
import '../widgets/section_card.dart';

class DetailPengumumanScreen extends StatelessWidget {
  const DetailPengumumanScreen({
    super.key,
    required this.judul,
    required this.isi,
    required this.tanggal,
    this.nomor,
    this.pembuat,
    this.lampiran,
    this.namaLampiran,
  });

  final String judul;
  final String isi;
  final String tanggal;
  final String? nomor;
  final String? pembuat;
  final String? lampiran;
  final String? namaLampiran;

  @override
  Widget build(BuildContext context) {
    final LampiranPengumuman? lampiranData = LampiranPengumuman.fromJsonValue(
      lampiran,
      namaFileFallback: namaLampiran,
    );

    return Scaffold(
      appBar: GlassAppBar(title: const Text('Detail Pengumuman')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: const Icon(
                      Icons.campaign_outlined,
                      color: AppColors.primary,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      judul,
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              if (nomor != null && nomor!.isNotEmpty) ...[
                const SizedBox(height: 14),
                Row(
                  children: [
                    const Icon(
                      Icons.confirmation_number_outlined,
                      size: 14,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      nomor!,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ],
              if (pembuat != null && pembuat!.isNotEmpty) ...[
                const SizedBox(height: 14),
                Row(
                  children: [
                    const Icon(
                      Icons.person_outline,
                      size: 14,
                      color: AppColors.textSecondary,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Dibuat oleh $pembuat',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 14),
              Row(
                children: [
                  const Icon(
                    Icons.calendar_today_outlined,
                    size: 14,
                    color: AppColors.textSecondary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    _formatTanggal(tanggal),
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              SectionCard(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isi,
                      style: const TextStyle(
                        fontSize: 14,
                        height: 1.6,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    if (lampiranData != null) ...[
                      const SizedBox(height: 16),
                      const Divider(color: AppColors.border),
                      const SizedBox(height: 12),
                      const Text(
                        'Lampiran',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      LampiranPreview(
                        lampiran: lampiranData,
                        allowPlayback: true,
                        showShare: true,
                        shareText: judul,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatTanggal(String raw) {
    final DateTime? date = DateTime.tryParse(raw);
    if (date == null) return raw;
    return DateFormat('d MMMM yyyy', 'id_ID').format(date);
  }
}
