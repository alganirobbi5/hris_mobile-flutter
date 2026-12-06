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
    final bool compact = MediaQuery.sizeOf(context).width < 360;

    final Widget body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Container(
              width: compact ? 32 : 36,
              height: compact ? 32 : 36,
              decoration: BoxDecoration(
                color: const Color(0xFFF4F6FA),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.border),
              ),
              child: Icon(Icons.description_outlined, size: compact ? 16 : 18, color: AppColors.textPrimary),
            ),
            SizedBox(width: compact ? 10 : 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    data.nomor.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.1,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    data.judul,
                    maxLines: featured ? 3 : 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: featured ? (compact ? 17 : 20) : (compact ? 14.5 : 15.5),
                      fontWeight: FontWeight.w800,
                      height: 1.3,
                      letterSpacing: -0.2,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
            if (isHr && (onEdit != null || onDelete != null))
              PopupMenuButton<String>(
                tooltip: 'Opsi dokumen',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                icon: const Icon(Icons.more_horiz_rounded, color: AppColors.textSecondary),
                onSelected: (String value) {
                  if (value == 'edit') onEdit?.call();
                  if (value == 'delete') onDelete?.call();
                },
                itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
                  if (onEdit != null)
                    const PopupMenuItem<String>(value: 'edit', child: Text('Edit Dokumen')),
                  if (onDelete != null)
                    const PopupMenuItem<String>(value: 'delete', child: Text('Hapus Dokumen')),
                ],
              ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            _MetaChip(icon: Icons.apartment_outlined, label: data.divisiLabel),
            _MetaChip(icon: Icons.calendar_today_outlined, label: data.tanggal),
            if (lampiran.isNotEmpty)
              _MetaChip(icon: Icons.attach_file_rounded, label: '${lampiran.length} Lampiran'),
          ],
        ),
        if (data.deskripsi.isNotEmpty) ...<Widget>[
          const SizedBox(height: 12),
          Text(
            data.deskripsi,
            maxLines: featured ? 3 : 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12.5, height: 1.6, color: AppColors.textSecondary),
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
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
              ),
            ),
        ],
        const SizedBox(height: 14),
        const Divider(height: 1, color: AppColors.border),
        const SizedBox(height: 10),
        Row(
          children: const <Widget>[
            Text(
              'BACA DOKUMEN',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 1,
                color: AppColors.textPrimary,
              ),
            ),
            Spacer(),
            Icon(Icons.arrow_forward_rounded, size: 16, color: AppColors.textPrimary),
          ],
        ),
      ],
    );

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: EdgeInsets.all(featured ? (compact ? 16 : 20) : (compact ? 14 : 16)),
            child: featured
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: AppColors.textPrimary,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Text(
                          'DOKUMEN UTAMA',
                          style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: 1.2, color: Colors.white),
                        ),
                      ),
                      const SizedBox(height: 14),
                      body,
                    ],
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Container(
                        width: 4,
                        height: 92,
                        decoration: BoxDecoration(
                          color: AppColors.textPrimary,
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                      SizedBox(width: compact ? 10 : 14),
                      Expanded(child: body),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F8FB),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 13, color: AppColors.textSecondary),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}
