import 'package:flutter/material.dart';

import '../services/kuota_cuti_log_service.dart';
import '../theme/app_theme.dart';
import 'section_card.dart';

class KuotaCutiLogCard extends StatelessWidget {
  const KuotaCutiLogCard({
    super.key,
    required this.items,
    this.isLoading = false,
    this.error,
    this.onRefresh,
    this.showEmployeeName = true,
    this.title = 'Log Perubahan Kuota Cuti',
    this.height,
  });

  final List<KuotaCutiLogItem> items;
  final bool isLoading;
  final String? error;
  final VoidCallback? onRefresh;
  final bool showEmployeeName;
  final String title;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final Widget content = isLoading
        ? const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(child: CircularProgressIndicator()),
          )
        : error != null
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    error!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  if (onRefresh != null)
                    TextButton.icon(
                      onPressed: onRefresh,
                      icon: const Icon(Icons.refresh_rounded, size: 16),
                      label: const Text('Coba lagi'),
                    ),
                ],
              )
            : items.isEmpty
                ? const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Center(
                      child: Text(
                        'Belum ada log perubahan kuota cuti',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  )
                : ListView.separated(
                    shrinkWrap: true,
                    physics: const ClampingScrollPhysics(),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const Divider(
                      height: 16,
                      color: AppColors.border,
                    ),
                    itemBuilder: (BuildContext context, int index) =>
                        _buildItem(items[index]),
                  );

    Widget card = SectionCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(
                Icons.history_rounded,
                size: 17,
                color: AppColors.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              if (onRefresh != null)
                IconButton(
                  onPressed: onRefresh,
                  tooltip: 'Muat ulang log kuota',
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  color: AppColors.primary,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 32,
                    minHeight: 32,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          content,
        ],
      ),
    );

    if (height != null) {
      card = SizedBox(height: height, child: card);
    }
    return card;
  }

  Widget _buildItem(KuotaCutiLogItem item) {
    final Color warna =
        item.isTambah ? AppColors.success : AppColors.danger;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Text(
              _formatTanggal(item.tanggal),
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: warna.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '${item.isTambah ? '+Tambah' : '-Kurangi'} ${item.days} hari',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: warna,
                ),
              ),
            ),
          ],
        ),
        if (showEmployeeName && item.employeeName.isNotEmpty) ...<Widget>[
          const SizedBox(height: 5),
          Text(
            item.employeeName,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
        ],
        if (item.hrName.isNotEmpty) ...<Widget>[
          const SizedBox(height: 5),
          Text(
            'HR: ${item.hrName}',
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
        ],
        const SizedBox(height: 5),
        Text(
          'Sisa kuota: ${item.sebelum} → ${item.sesudah} hari',
          style: const TextStyle(
            fontSize: 12,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Alasan: ${item.reason}',
          style: const TextStyle(
            fontSize: 12,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }

  static String _formatTanggal(String value) {
    final String trimmed = value.trim();
    if (trimmed.isEmpty || trimmed == '-') return '-';
    final DateTime? parsed = DateTime.tryParse(trimmed);
    if (parsed == null) return trimmed;
    final String day = parsed.day.toString().padLeft(2, '0');
    final String month = parsed.month.toString().padLeft(2, '0');
    return '$day/$month/${parsed.year}';
  }
}
