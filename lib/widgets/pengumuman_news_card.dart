import 'package:flutter/material.dart';

import '../models/lampiran_pengumuman.dart';
import '../services/pengumuman_service.dart';
import '../theme/app_theme.dart';
import 'lampiran_preview.dart';
import 'pengumuman_interaksi_bar.dart';

class PengumumanNewsCard extends StatelessWidget {
  const PengumumanNewsCard({
    super.key,
    required this.item,
    required this.onTap,
    this.onEdit,
    this.onDelete,
    this.isHr = false,
    this.featured = false,
  });

  final PengumumanItem item;
  final VoidCallback onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final bool isHr;
  final bool featured;

  String get _pembuat {
    final String value = (item.pembuatTampil ?? '').trim();
    return value.isEmpty ? 'HR' : value;
  }

  @override
  Widget build(BuildContext context) {
    final List<LampiranPengumuman> lampiranList =
        LampiranPengumuman.listFromJsonValue(
          item.lampiran,
          namaFileFallback: item.namaLampiran,
        );

    final Widget content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (featured)
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text(
              'BERITA UTAMA',
              style: TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.4,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                (item.nomor ?? 'PENGUMUMAN').toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              PengumumanItem.formatTanggal(item.tanggal).toUpperCase(),
              style: const TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.4,
                color: AppColors.textSecondary,
              ),
            ),
            if (isHr && (onEdit != null || onDelete != null)) ...<Widget>[
              const SizedBox(width: 4),
              if (onEdit != null)
                SizedBox(
                  width: 32,
                  height: 32,
                  child: IconButton(
                    padding: EdgeInsets.zero,
                    visualDensity: VisualDensity.compact,
                    tooltip: 'Edit',
                    icon: const Icon(Icons.edit_outlined, size: 17),
                    color: AppColors.textSecondary,
                    onPressed: onEdit,
                  ),
                ),
              if (onDelete != null)
                SizedBox(
                  width: 32,
                  height: 32,
                  child: IconButton(
                    padding: EdgeInsets.zero,
                    visualDensity: VisualDensity.compact,
                    tooltip: 'Hapus',
                    icon: const Icon(Icons.delete_outline, size: 17),
                    color: AppColors.textSecondary,
                    onPressed: onDelete,
                  ),
                ),
            ],
          ],
        ),
        const SizedBox(height: 10),
        const Divider(height: 1, thickness: 1, color: AppColors.border),
        const SizedBox(height: 14),
        Text(
          item.judul,
          maxLines: featured ? 3 : 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: featured ? 21 : 16,
            fontWeight: FontWeight.w800,
            height: 1.25,
            letterSpacing: -0.3,
            color: AppColors.textPrimary,
          ),
        ),
        if ((item.targetType ?? item.targetPenerima ?? 'all').toLowerCase() !=
            'all') ...<Widget>[
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              item.targetLabel,
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
          ),
        ],
        const SizedBox(height: 8),
        Text(
          item.isi,
          maxLines: featured ? 3 : 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 12.5,
            height: 1.55,
            color: AppColors.textSecondary,
          ),
        ),
        if (lampiranList.isNotEmpty) ...<Widget>[
          const SizedBox(height: 12),
          LampiranPreview(
            lampiran: lampiranList.first,
            compact: true,
            allowPlayback: true,
            allowOpen: true,
            showShare: true,
          ),
          if (lampiranList.length > 1)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                '+${lampiranList.length - 1} lampiran lainnya',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
        ],
        const SizedBox(height: 14),
        Row(
          children: <Widget>[
            Container(
              width: 24,
              height: 24,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.border),
                borderRadius: BorderRadius.circular(50),
              ),
              child: Text(
                _pembuat.substring(0, 1).toUpperCase(),
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                _pembuat,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            const Text(
              'BACA',
              style: TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 1,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(width: 4),
            const Icon(
              Icons.arrow_forward_rounded,
              size: 14,
              color: AppColors.textPrimary,
            ),
          ],
        ),
        const SizedBox(height: 10),
        const Divider(height: 1, color: AppColors.border),
        const SizedBox(height: 2),
        PengumumanInteraksiBar(item: item),
      ],
    );

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.border, width: featured ? 1.4 : 1),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.all(featured ? 20 : 16),
            child: featured
                ? content
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Container(
                        width: 2,
                        constraints: const BoxConstraints(minHeight: 96),
                        color: AppColors.textPrimary,
                      ),
                      const SizedBox(width: 14),
                      Expanded(child: content),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
