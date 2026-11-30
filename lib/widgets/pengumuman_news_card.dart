import 'package:flutter/material.dart';

import '../models/lampiran_pengumuman.dart';
import '../services/pengumuman_service.dart';
import '../theme/app_theme.dart';
import 'lampiran_preview.dart';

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
    final LampiranPengumuman? lampiran = LampiranPengumuman.fromJsonValue(
      item.lampiran,
      namaFileFallback: item.namaLampiran,
    );
    final Color textColor = featured ? Colors.white : AppColors.textPrimary;
    final Color mutedColor =
        featured ? Colors.white70 : AppColors.textSecondary;

    final Widget content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (featured)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(999),
            ),
            child: const Text(
              'BERITA UTAMA',
              style: TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w800,
                letterSpacing: 1,
                color: Colors.white,
              ),
            ),
          ),
        if (featured) const SizedBox(height: 12),
        Row(
          children: <Widget>[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: featured
                    ? Colors.white.withValues(alpha: 0.16)
                    : AppColors.primary.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(7),
              ),
              child: Text(
                (item.nomor ?? 'PENGUMUMAN').toUpperCase(),
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                  color: featured ? Colors.white : AppColors.primary,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                PengumumanItem.formatTanggal(item.tanggal),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 10.5, color: mutedColor),
              ),
            ),
            if (isHr && (onEdit != null || onDelete != null)) ...<Widget>[
              if (onEdit != null)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Edit',
                  icon: Icon(Icons.edit_outlined, size: 18, color: mutedColor),
                  onPressed: onEdit,
                ),
              if (onDelete != null)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Hapus',
                  icon: Icon(Icons.delete_outline, size: 18, color: mutedColor),
                  onPressed: onDelete,
                ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        Text(
          item.judul,
          maxLines: featured ? 3 : 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: featured ? 19 : 15.5,
            fontWeight: FontWeight.w800,
            height: 1.3,
            color: textColor,
          ),
        ),
        const SizedBox(height: 7),
        Text(
          item.isi,
          maxLines: featured ? 3 : 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: featured ? 12.5 : 12,
            height: 1.5,
            color: mutedColor,
          ),
        ),
        if (lampiran != null) ...<Widget>[
          const SizedBox(height: 10),
          LampiranPreview(lampiran: lampiran, compact: true),
        ],
        SizedBox(height: featured ? 14 : 12),
        Divider(height: 1, color: featured ? Colors.white24 : AppColors.border),
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
            CircleAvatar(
              radius: 13,
              backgroundColor: featured
                  ? Colors.white.withValues(alpha: 0.20)
                  : AppColors.primary.withValues(alpha: 0.10),
              child: Text(
                _pembuat.substring(0, 1).toUpperCase(),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: featured ? Colors.white : AppColors.primary,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                _pembuat,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 10.5, color: mutedColor),
              ),
            ),
            Text(
              'Baca berita',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: featured ? Colors.white : AppColors.primary,
              ),
            ),
            Icon(
              Icons.arrow_forward_rounded,
              size: 14,
              color: featured ? Colors.white : AppColors.primary,
            ),
          ],
        ),
      ],
    );

    return Container(
      decoration: BoxDecoration(
        color: featured ? null : AppColors.surface,
        gradient: featured
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[
                  Color(0xFF312E81),
                  Color(0xFF6D28D9),
                  Color(0xFFBE185D),
                ],
              )
            : null,
        borderRadius: BorderRadius.circular(22),
        border: featured ? null : Border.all(color: AppColors.border),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: (featured ? AppColors.primary : AppColors.textPrimary)
                .withValues(alpha: 0.08),
            blurRadius: featured ? 24 : 14,
            offset: Offset(0, featured ? 10 : 5),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: featured
                  ? content
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Container(
                          width: 3,
                          height: 108,
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.45),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(child: content),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
