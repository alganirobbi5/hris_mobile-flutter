import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/lampiran_pengumuman.dart';
import '../services/pengumuman_service.dart';
import '../theme/app_theme.dart';
import '../widgets/glass_app_bar.dart';
import '../widgets/lampiran_preview.dart';
import '../widgets/pengumuman_interaksi_bar.dart';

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
    this.targetPenerima,
    this.item,
  });

  final String judul;
  final String isi;
  final String tanggal;
  final String? nomor;
  final String? pembuat;
  final String? lampiran;
  final String? namaLampiran;
  final String? targetPenerima;
  final PengumumanItem? item;

  @override
  Widget build(BuildContext context) {
    final List<LampiranPengumuman> lampiranList =
        LampiranPengumuman.listFromJsonValue(
          lampiran,
          namaFileFallback: namaLampiran,
        );
    final String namaPembuat = (pembuat ?? '').trim().isEmpty
        ? 'HR'
        : pembuat!.trim();

    return Scaffold(
      appBar: const GlassAppBar(title: Text('Detail Pengumuman')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Text(
                    'PENGUMUMAN',
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 2,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const Spacer(),
                  if ((nomor ?? '').trim().isNotEmpty)
                    Text(
                      nomor!.trim().toUpperCase(),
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
                judul,
                style: const TextStyle(
                  fontSize: 25,
                  fontWeight: FontWeight.w800,
                  height: 1.25,
                  letterSpacing: -0.6,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 16),
              Builder(
                builder: (BuildContext context) {
                  final String raw = (targetPenerima ?? '')
                      .trim()
                      .toLowerCase();
                  final bool isAll =
                      raw.isEmpty ||
                      raw == 'all' ||
                      raw == 'semua' ||
                      raw == 'semua karyawan';
                  if (isAll) return const SizedBox.shrink();
                  final String label = (targetPenerima ?? '').trim();
                  if (label.isEmpty) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: AppColors.primary.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Text(
                        'Target: $label',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  );
                },
              ),
              Row(
                children: <Widget>[
                  Container(
                    width: 28,
                    height: 28,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      border: Border.all(color: AppColors.border),
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      namaPembuat.substring(0, 1).toUpperCase(),
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          namaPembuat,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _formatTanggal(tanggal),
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
              Text(
                isi,
                style: const TextStyle(
                  fontSize: 14,
                  height: 1.75,
                  color: AppColors.textPrimary,
                ),
              ),
              if (lampiranList.isNotEmpty) ...<Widget>[
                const SizedBox(height: 24),
                const Divider(height: 1, color: AppColors.border),
                const SizedBox(height: 16),
                Text(
                  lampiranList.length > 1
                      ? 'LAMPIRAN (${lampiranList.length})'
                      : 'LAMPIRAN',
                  style: const TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.6,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                for (int i = 0; i < lampiranList.length; i++) ...<Widget>[
                  if (i > 0) const SizedBox(height: 12),
                  LampiranPreview(
                    lampiran: lampiranList[i],
                    allowPlayback: true,
                    allowOpen: true,
                    showShare: true,
                    showDownload: true,
                    shareText: judul,
                  ),
                ],
              ],
              if (item != null) ...<Widget>[
                const SizedBox(height: 24),
                const Divider(height: 1, color: AppColors.border),
                const SizedBox(height: 2),
                PengumumanInteraksiBar(item: item!),
              ],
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
