import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../services/birthday_service.dart';
import '../theme/app_theme.dart';
import '../widgets/section_card.dart';

class BirthdayCard extends StatefulWidget {
  const BirthdayCard({super.key});

  @override
  State<BirthdayCard> createState() => _BirthdayCardState();
}

class _BirthdayCardState extends State<BirthdayCard> {
  List<BirthdayPerson> _daftar = const <BirthdayPerson>[];
  bool _dimuat = false;

  @override
  void initState() {
    super.initState();
    _muat();
  }

  Future<void> _muat() async {
    final List<BirthdayPerson> hasil = await BirthdayService.loadUpcoming();
    if (!mounted) return;
    setState(() {
      _daftar = hasil;
      _dimuat = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_dimuat || _daftar.isEmpty) return const SizedBox.shrink();

    final DateTime now = DateTime.now();
    return SectionCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.warning.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  Icons.cake_outlined,
                  size: 19,
                  color: AppColors.warning,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'ULANG TAHUN',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.7,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (final BirthdayPerson person in _daftar) ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    person.nama,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  DateFormat('d MMM', 'id_ID').format(person.tanggalLahir),
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: person.isHariIni(now)
                        ? AppColors.warning.withValues(alpha: 0.16)
                        : AppColors.primary.withValues(alpha: 0.09),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    person.labelHariIni(now),
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: person.isHariIni(now)
                          ? AppColors.warning
                          : AppColors.primary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}
