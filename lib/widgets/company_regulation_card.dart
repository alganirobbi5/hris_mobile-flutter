import 'package:flutter/material.dart';

import '../models/company_regulation.dart';
import '../models/lampiran_pengumuman.dart';
import '../theme/app_theme.dart';
import 'lampiran_preview.dart';

class CompanyRegulationCard extends StatelessWidget {
  const CompanyRegulationCard({
    super.key,
    required this.doc,
    required this.onTap,
    this.onEdit,
    this.onDelete,
    this.isHr = false,
    this.featured = false,
  });

  final Map<String, dynamic> doc;
  final VoidCallback onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final bool isHr;
  final bool featured;

  @override
  Widget build(BuildContext context) {
    final CompanyRegulationDoc data = CompanyRegulationDoc(doc);
    final List<LampiranPengumuman> lampiran = data.lampiran;

    final Widget content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (featured)
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text(
              'DOKUMEN UTAMA',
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
                data.nomor.toUpperCase(),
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
              data.tanggal.toUpperCase(),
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
          data.judul,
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
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: <Widget>[
            _chip(data.divisi),
            if (data.kategori != '-') _chip(data.kategori),
          ],
        ),
        if (data.deskripsi.isNotEmpty) ...<Widget>[
          const SizedBox(height: 8),
          Text(
            data.deskripsi,
            maxLines: featured ? 3 : 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12.5,
              height: 1.55,
              color: AppColors.textSecondary,
            ),
          ),
        ],
        if (lampiran.isNotEmpty) ...<Widget>[
          const SizedBox(height: 12),
          LampiranPreview(
            lampiran: lampiran.first,
            compact: true,
            allowPlayback: true,
            allowOpen: true,
            showDownload: true,
            showShare: true,
          ),
          if (lampiran.length > 1)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                '+${lampiran.length - 1} lampiran lainnya',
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
                data.divisi.substring(0, 1).toUpperCase(),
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
                data.divisi,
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

  Widget _chip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: AppColors.primary,
        ),
      ),
    );
  }
}
