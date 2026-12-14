import 'package:flutter/material.dart';

import '../services/birthday_service.dart';
import '../services/holidays_service.dart';
import '../theme/app_theme.dart';

/// Kalender bulanan hari libur & acara perusahaan.
///
/// Hari bertanda merah bila memiliki acara. Khusus HR, acara bisa ditambah
/// (hanya penjelasan acara) atau dihapus dari sheet detail hari.
class KalenderLibur extends StatefulWidget {
  const KalenderLibur({
    super.key,
    required this.holidays,
    required this.isHr,
    this.birthdays = const <BirthdayPerson>[],
    this.isLoading = false,
    this.onAdd,
    this.onDelete,
    this.onChanged,
  });

  final List<HolidayItem> holidays;
  final List<BirthdayPerson> birthdays;
  final bool isHr;
  final bool isLoading;
  final Future<void> Function(DateTime date, String keterangan)? onAdd;
  final Future<void> Function(int id)? onDelete;
  final VoidCallback? onChanged;

  @override
  State<KalenderLibur> createState() => _KalenderLiburState();
}

class _KalenderLiburState extends State<KalenderLibur> {
  static const List<String> _namaBulan = <String>[
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];
  static const List<String> _namaHari = <String>[
    'Sen',
    'Sel',
    'Rab',
    'Kam',
    'Jum',
    'Sab',
    'Min',
  ];

  late DateTime _bulan;

  @override
  void initState() {
    super.initState();
    final DateTime now = DateTime.now();
    _bulan = DateTime(now.year, now.month);
  }

  List<HolidayItem> _acaraPada(DateTime tanggal) {
    return widget.holidays.where((HolidayItem item) {
      final DateTime? date = item.dateTime;
      return date != null &&
          date.year == tanggal.year &&
          date.month == tanggal.month &&
          date.day == tanggal.day;
    }).toList();
  }

  List<BirthdayPerson> _ultahPada(DateTime tanggal) {
    return widget.birthdays.where((BirthdayPerson p) {
      final DateTime d = p.tanggalLahir;
      return d.month == tanggal.month && d.day == tanggal.day;
    }).toList();
  }

  bool _hariIni(DateTime tanggal) {
    final DateTime now = DateTime.now();
    return tanggal.year == now.year &&
        tanggal.month == now.month &&
        tanggal.day == now.day;
  }

  void _geserBulan(int delta) {
    setState(() => _bulan = DateTime(_bulan.year, _bulan.month + delta));
  }

  Future<void> _bukaHari(DateTime tanggal) async {
    final List<HolidayItem> acara = _acaraPada(tanggal);
    final bool berubah = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _DetailHariSheet(
        tanggal: tanggal,
        acara: acara,
        birthdays: _ultahPada(tanggal),
        isHr: widget.isHr,
        onAdd: widget.onAdd,
        onDelete: widget.onDelete,
      ),
    ) == true;
    if (berubah) widget.onChanged?.call();
  }

  @override
  Widget build(BuildContext context) {
    final int hariDalamBulan = DateTime(_bulan.year, _bulan.month + 1, 0).day;
    final int offset = DateTime(_bulan.year, _bulan.month, 1).weekday - 1;
    final int total = offset + hariDalamBulan;
    final int jumlahBaris = (total / 7).ceil();

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppColors.textPrimary.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(
                Icons.calendar_month_rounded,
                size: 18,
                color: AppColors.primary,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Hari Libur Terdekat',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              TextButton(
                onPressed: () {
                  final DateTime now = DateTime.now();
                  setState(() => _bulan = DateTime(now.year, now.month));
                },
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  visualDensity: VisualDensity.compact,
                ),
                child: const Text('Hari ini', style: TextStyle(fontSize: 11)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              IconButton(
                tooltip: 'Bulan sebelumnya',
                onPressed: () => _geserBulan(-1),
                icon: const Icon(Icons.chevron_left_rounded),
                visualDensity: VisualDensity.compact,
              ),
              Expanded(
                child: Text(
                  '${_namaBulan[_bulan.month - 1]} ${_bulan.year}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Bulan berikutnya',
                onPressed: () => _geserBulan(1),
                icon: const Icon(Icons.chevron_right_rounded),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: <Widget>[
              for (final String hari in _namaHari)
                Expanded(
                  child: Text(
                    hari,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          if (widget.isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(child: CircularProgressIndicator()),
            )
          else
            for (int baris = 0; baris < jumlahBaris; baris++)
              Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Row(
                  children: <Widget>[
                    for (int kolom = 0; kolom < 7; kolom++)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2.5),
                          child: _selHari(baris * 7 + kolom - offset + 1, hariDalamBulan),
                        ),
                      ),
                  ],
                ),
              ),
          if (!widget.isLoading && widget.holidays.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 8, bottom: 2),
              child: Text(
                'Belum ada hari libur terdekat.',
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: AppColors.danger,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              const Text(
                'Ada hari libur / acara',
                style: TextStyle(fontSize: 10.5, color: AppColors.textSecondary),
              ),
              const Spacer(),
              if (widget.isHr)
                const Text(
                  'Ketuk tanggal untuk menambah acara',
                  style: TextStyle(fontSize: 10, color: AppColors.textSecondary),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _selHari(int hari, int hariDalamBulan) {
    if (hari < 1 || hari > hariDalamBulan) {
      return const SizedBox(height: 40);
    }
    final DateTime tanggal = DateTime(_bulan.year, _bulan.month, hari);
    final List<HolidayItem> acara = _acaraPada(tanggal);
    final bool adaAcara = acara.isNotEmpty;
    final bool adaUltah = _ultahPada(tanggal).isNotEmpty;
    final bool hariIni = _hariIni(tanggal);
    final bool akhirPekan = tanggal.weekday >= 6;

    final Color latar = hariIni
        ? AppColors.primary.withValues(alpha: 0.14)
        : (adaAcara || adaUltah)
            ? AppColors.primary.withValues(alpha: 0.07)
            : akhirPekan
                ? AppColors.field
                : AppColors.surface;
    final Color tepi = hariIni
        ? AppColors.primary
        : adaAcara
            ? AppColors.primary.withValues(alpha: 0.30)
            : AppColors.border;

    return GestureDetector(
      onTap: () => _bukaHari(tanggal),
      child: Container(
        height: 40,
        decoration: BoxDecoration(
          color: latar,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: tepi, width: hariIni ? 1.4 : 1),
        ),
        child: Stack(
          children: <Widget>[
            Center(
              child: Text(
                '$hari',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: adaAcara || hariIni
                      ? FontWeight.w800
                      : FontWeight.w600,
                  color: hariIni
                      ? AppColors.primary
                      : (adaAcara
                          ? AppColors.textPrimary
                          : AppColors.textSecondary),
                ),
              ),
            ),
            if (adaAcara)
              Positioned(
                top: 3,
                left: 3,
                child: Semantics(
                  key: ValueKey<String>('badge-acara-$hari'),
                  label: 'Ada acara',
                  child: Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: AppColors.danger,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 1),
                    ),
                  ),
                ),
              ),
            if (adaUltah)
              const Positioned(
                top: 1,
                right: 3,
                child: Text('🥳', style: TextStyle(fontSize: 9)),
              ),
          ],
        ),
      ),
    );
  }
}

class _DetailHariSheet extends StatefulWidget {
  const _DetailHariSheet({
    required this.tanggal,
    required this.acara,
    required this.isHr,
    this.birthdays = const <BirthdayPerson>[],
    this.onAdd,
    this.onDelete,
  });

  final DateTime tanggal;
  final List<HolidayItem> acara;
  final List<BirthdayPerson> birthdays;
  final bool isHr;
  final Future<void> Function(DateTime date, String keterangan)? onAdd;
  final Future<void> Function(int id)? onDelete;

  @override
  State<_DetailHariSheet> createState() => _DetailHariSheetState();
}

class _DetailHariSheetState extends State<_DetailHariSheet> {
  final TextEditingController _keterangan = TextEditingController();
  bool _isSaving = false;
  String? _error;

  @override
  void dispose() {
    _keterangan.dispose();
    super.dispose();
  }

  String get _tanggalLabel =>
      '${widget.tanggal.day} '
      '${_KalenderLiburState._namaBulan[widget.tanggal.month - 1]} '
      '${widget.tanggal.year}';

  Future<void> _tambah() async {
    final String teks = _keterangan.text.trim();
    if (teks.isEmpty) {
      setState(() => _error = 'Penjelasan acara wajib diisi.');
      return;
    }
    setState(() {
      _isSaving = true;
      _error = null;
    });
    try {
      await widget.onAdd!(widget.tanggal, teks);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _hapus(HolidayItem item) async {
    setState(() => _isSaving = true);
    try {
      await widget.onDelete!(item.id);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            Row(
              children: <Widget>[
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.event_note_rounded,
                    color: AppColors.primary,
                    size: 21,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        _tanggalLabel,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.acara.isEmpty
                            ? 'Belum ada acara pada hari ini.'
                            : '${widget.acara.length} acara pada hari ini.',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            for (final HolidayItem item in widget.acara)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.field,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Container(
                      width: 8,
                      height: 8,
                      margin: const EdgeInsets.only(top: 4),
                      decoration: BoxDecoration(
                        color: item.isNational
                            ? AppColors.danger
                            : AppColors.primary,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            item.title.isEmpty ? 'Hari Libur' : item.title,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          if (item.description.trim().isNotEmpty) ...<Widget>[
                            const SizedBox(height: 3),
                            Text(
                              item.description,
                              style: const TextStyle(
                                fontSize: 11.5,
                                height: 1.4,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                          const SizedBox(height: 4),
                          Text(
                            item.jenisLabel,
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              color: item.isNational
                                  ? AppColors.danger
                                  : AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (widget.isHr &&
                        !item.isNational &&
                        widget.onDelete != null)
                      IconButton(
                        tooltip: 'Hapus acara',
                        visualDensity: VisualDensity.compact,
                        onPressed: _isSaving ? null : () => _hapus(item),
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          size: 19,
                          color: AppColors.danger,
                        ),
                      ),
                  ],
                ),
              ),
            for (final BirthdayPerson p in widget.birthdays)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.warning.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppColors.warning.withValues(alpha: 0.30),
                  ),
                ),
                child: Row(
                  children: <Widget>[
                    const Text('🥳', style: TextStyle(fontSize: 20)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '${p.nama} berulang tahun hari ini',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            if (widget.isHr && widget.onAdd != null) ...<Widget>[
              const SizedBox(height: 6),
              const Text(
                'PENJELASAN ACARA',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _keterangan,
                minLines: 2,
                maxLines: 4,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  hintText: 'Contoh: Rapat koordinasi divisi',
                  errorText: _error,
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _isSaving ? null : _tambah,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Tambah Acara'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
