import 'package:flutter/material.dart';

import '../services/app_session.dart';
import '../services/company_option_service.dart';
import '../services/cuti_kategori.dart';
import '../services/izin_keluar_service.dart';
import '../services/pengajuan_kategori_service.dart';
import '../services/riwayat_cuti_service.dart';
import '../theme/app_theme.dart';
import '../widgets/section_card.dart';
import '../screens/riwayat_detail_screen.dart';

class RiwayatCutiIzinKeluar extends StatefulWidget {
  const RiwayatCutiIzinKeluar({
    super.key,
    this.cutiLoader,
    this.izinLoader,
    this.maksItem,
    this.onHistory,
  });

  final Future<List<RiwayatCutiItem>> Function()? cutiLoader;
  final Future<List<IzinKeluarItem>> Function()? izinLoader;
  final int? maksItem;
  final VoidCallback? onHistory;

  @override
  State<RiwayatCutiIzinKeluar> createState() => _RiwayatCutiIzinKeluarState();
}

class _RiwayatCutiIzinKeluarState extends State<RiwayatCutiIzinKeluar> {
  static const String _labelCuti = 'Riwayat Cuti';
  static const String _labelIzin = 'Riwayat Izin Keluar';
  static const List<String> _bulan = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  String? _selectedFilterType;
  String _tipeCuti = 'Semua Tipe Cuti';
  String _tipeIzin = 'Semua Tipe Izin';
  List<String> _daftarCuti = const <String>['Semua Tipe Cuti'];
  List<String> _daftarIzin = const <String>['Semua Tipe Izin'];
  bool _isLoading = true;
  String? _error;
  List<_RiwayatItem> _items = const <_RiwayatItem>[];
  int? _ownEmployeeId;
  int? _ownUserId;

  @override
  void initState() {
    super.initState();
    CompanyOptionService.revision.addListener(_onOptionsChanged);
    _fetch();
    _muatKategori();
  }

  @override
  void dispose() {
    CompanyOptionService.revision.removeListener(_onOptionsChanged);
    super.dispose();
  }

  void _onOptionsChanged() => _muatKategori();

  Future<void> _muatKategori() async {
    final List<List<String>> hasil = await Future.wait<List<String>>(
      <Future<List<String>>>[
        PengajuanKategoriService.cutiDenganSemua(),
        PengajuanKategoriService.izinDenganSemua(),
      ],
    );
    if (!mounted) return;
    setState(() {
      _daftarCuti = hasil[0];
      _daftarIzin = hasil[1];
    });
  }

  Future<void> _fetch() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      _ownEmployeeId = await AppSession.currentEmployeeId();
      _ownUserId = await AppSession.resolveUserId();
      final Future<List<RiwayatCutiItem>> cutiFuture =
          (widget.cutiLoader ??
          () => RiwayatCutiService.fetch(scope: 'personal'))();
      final Future<List<IzinKeluarItem>> izinFuture =
          (widget.izinLoader ??
          () => IzinKeluarService.fetch(scope: 'personal'))();
      final List<dynamic> results = await Future.wait<dynamic>(
        <Future<dynamic>>[cutiFuture, izinFuture],
      );
      final List<_RiwayatItem> merged = <_RiwayatItem>[
        ...(results[0] as List<RiwayatCutiItem>)
            .where(
              (RiwayatCutiItem item) => _milikSendiri(
                employeeId: item.employeeId,
                userId: item.userId,
              ),
            )
            .map(_dariCuti),
        ...(results[1] as List<IzinKeluarItem>)
            .where(
              (IzinKeluarItem item) => _milikSendiri(
                employeeId: item.employeeId,
                userId: item.userId,
              ),
            )
            .map(_dariIzin),
      ]..sort((_RiwayatItem a, _RiwayatItem b) => b.urutan.compareTo(a.urutan));
      if (!mounted) return;
      setState(() {
        // Semua pengajuan pribadi ditampilkan, termasuk yang masih menunggu.
        _items = merged;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Gagal memuat riwayat cuti & izin keluar';
        _isLoading = false;
      });
    }
  }

  void _pilihFilter(String key) {
    setState(() {
      _selectedFilterType = _selectedFilterType == key ? null : key;
      if (key == 'cuti') _tipeCuti = 'Semua Tipe Cuti';
      if (key == 'izin') _tipeIzin = 'Semua Tipe Izin';
    });
  }

  bool _milikSendiri({required int? employeeId, required int? userId}) {
    // Tanpa identitas sesi (mis. Admin HR tanpa employee_id), data dari
    // endpoint yang sudah dibatasi server tidak boleh ikut tersaring habis.
    final bool punyaIdentitas = _ownUserId != null ||
        (_ownEmployeeId != null && _ownEmployeeId! > 0);
    if (!punyaIdentitas) return true;
    // Data personal sudah dibatasi server; item tanpa id pemilik jangan
    // ikut dibuang karena tidak bisa dibuktikan milik orang lain.
    if (employeeId == null && userId == null) return true;
    final bool matchUser =
        _ownUserId != null && userId != null && userId == _ownUserId;
    final bool matchEmployee =
        _ownEmployeeId != null &&
        _ownEmployeeId! > 0 &&
        employeeId != null &&
        employeeId == _ownEmployeeId;
    return matchUser || matchEmployee;
  }

  _RiwayatItem _dariCuti(RiwayatCutiItem item) {
    final DateTime? mulai = DateTime.tryParse(item.leavFrom);
    final DateTime? selesai = DateTime.tryParse(item.leavTo);
    final int durasi = (mulai != null && selesai != null)
        ? selesai.difference(mulai).inDays + 1
        : 0;
    final String waktu = durasi > 0
        ? '${_formatTanggal(item.leavFrom)} - '
              '${_formatTanggal(item.leavTo)} • $durasi hari'
        : '${_formatTanggal(item.leavFrom)} - ${_formatTanggal(item.leavTo)}';
    final String status = _statusLabel(item.status);
    final String keputusan = item.approvedByName.isEmpty
        ? ''
        : '$status oleh ${item.approvedByName}';
    final String jam =
        CutiKategori.isSetengahHari(item.category) &&
            item.startTime.isNotEmpty &&
            item.endTime.isNotEmpty
        ? '${_formatJam(item.startTime)} - ${_formatJam(item.endTime)}'
        : '';
    return _RiwayatItem(
      jenis: 'Cuti',
      judul: item.type,
      status: status,
      waktu: waktu,
      keterangan: '',
      kategoriCuti: item.category,
      jamCuti: jam,
      alasan: item.alasan,
      tujuan: item.targetLeaderName,
      keputusan: keputusan,
      approvedByName: item.approvedByName,
      catatan: item.catatanLeader.isNotEmpty
          ? item.catatanLeader
          : item.komentar,
      urutan: _waktuUrutan(item.createdAt, item.leavFrom),
    );
  }

  _RiwayatItem _dariIzin(IzinKeluarItem item) {
    final String jam = '${item.jamKeluarPendek} - ${item.jamKembaliPendek}';
    final String status = _statusLabel(item.status);
    final String keputusan = item.approvedByName.isEmpty
        ? ''
        : '$status oleh ${item.approvedByName}';
    return _RiwayatItem(
      jenis: 'Izin Keluar',
      judul: item.kategori,
      status: status,
      waktu: '${_formatTanggal(item.tanggal)} • $jam',
      keterangan: item.kategori,
      alasan: item.alasan,
      tujuan: item.targetLeaderName,
      keputusan: keputusan,
      approvedByName: item.approvedByName,
      catatan: item.catatanHr,
      urutan: _waktuUrutan(item.createdAt, item.tanggal),
    );
  }

  static DateTime _waktuUrutan(String createdAt, String fallback) {
    return DateTime.tryParse(createdAt) ??
        DateTime.tryParse(fallback) ??
        DateTime.fromMillisecondsSinceEpoch(0);
  }

  static String _formatTanggal(String value) {
    final String trimmed = value.trim();
    if (trimmed.isEmpty || trimmed == '-') return '-';
    final DateTime? parsed = DateTime.tryParse(trimmed);
    if (parsed == null) return trimmed;
    return '${parsed.day} ${_bulan[parsed.month - 1]} ${parsed.year}';
  }

  static String _formatJam(String value) {
    final List<String> parts = value.trim().split(':');
    if (parts.length < 2) return value.trim();
    return '${parts[0].padLeft(2, '0')}:${parts[1].padLeft(2, '0')}';
  }

  static String _statusLabel(String status) {
    final String value = status.trim().toLowerCase();
    if (value == '2' ||
        value == 'disetujui' ||
        value == 'approved' ||
        value == 'approve') {
      return 'Disetujui';
    }
    if (value == '3' ||
        value == 'ditolak' ||
        value == 'rejected' ||
        value == 'reject') {
      return 'Ditolak';
    }
    return 'Menunggu';
  }

  static Color _statusColor(String status) {
    switch (_statusLabel(status)) {
      case 'Disetujui':
        return AppColors.success;
      case 'Ditolak':
        return AppColors.danger;
      default:
        return AppColors.pending;
    }
  }

  @override
  Widget build(BuildContext context) {
    final List<_RiwayatItem> terfilter = _items.where((_RiwayatItem item) {
      if (_selectedFilterType == 'cuti') {
        if (item.jenis != 'Cuti') return false;
        if (_tipeCuti != 'Semua Tipe Cuti' && item.kategoriCuti != _tipeCuti) {
          return false;
        }
      } else if (_selectedFilterType == 'izin') {
        if (item.jenis != 'Izin Keluar') return false;
        if (_tipeIzin != 'Semua Tipe Izin' && item.keterangan != _tipeIzin) {
          return false;
        }
      }
      return true;
    }).toList();
    final List<_RiwayatItem> tampil = widget.maksItem == null
        ? terfilter
        : terfilter.take(widget.maksItem!).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: _tombolFilter(
                label: _labelCuti,
                selected: _selectedFilterType == 'cuti',
                onTap: () => _pilihFilter('cuti'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _tombolFilter(
                label: _labelIzin,
                selected: _selectedFilterType == 'izin',
                onTap: () => _pilihFilter('izin'),
              ),
            ),
          ],
        ),
        if (_selectedFilterType == 'cuti') ...<Widget>[
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: _daftarCuti.contains(_tipeCuti)
                ? _tipeCuti
                : _daftarCuti.first,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Tipe Cuti'),
            items: _daftarCuti
                .map(
                  (String value) => DropdownMenuItem<String>(
                    value: value,
                    child: Text(value, overflow: TextOverflow.ellipsis),
                  ),
                )
                .toList(),
            onChanged: (String? value) {
              if (value == null) return;
              setState(() => _tipeCuti = value);
            },
          ),
        ],
        if (_selectedFilterType == 'izin') ...<Widget>[
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: _daftarIzin.contains(_tipeIzin)
                ? _tipeIzin
                : _daftarIzin.first,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Tipe Izin Keluar'),
            items: _daftarIzin
                .map(
                  (String value) => DropdownMenuItem<String>(
                    value: value,
                    child: Text(value, overflow: TextOverflow.ellipsis),
                  ),
                )
                .toList(),
            onChanged: (String? value) {
              if (value == null) return;
              setState(() => _tipeIzin = value);
            },
          ),
        ],
        const SizedBox(height: 12),
        if (_isLoading)
          const SectionCard(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 28),
              child: Center(child: CircularProgressIndicator()),
            ),
          )
        else if (_error != null)
          SectionCard(
            child: Column(
              children: <Widget>[
                Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                TextButton.icon(
                  onPressed: _fetch,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('Coba lagi'),
                ),
              ],
            ),
          )
        else if (tampil.isEmpty)
          SectionCard(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 26),
              child: Center(
                child: Text(
                  _items.isEmpty
                      ? 'Belum ada riwayat cuti & izin keluar'
                      : 'Tidak ada riwayat untuk filter ini',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ),
          )
        else
          ...tampil.map(
            (_RiwayatItem item) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _buildCard(item),
            ),
          ),
        if (widget.onHistory != null) ...<Widget>[
          const SizedBox(height: 4),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: widget.onHistory,
              icon: const Icon(Icons.history_rounded, size: 18),
              label: const Text('History'),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _tombolFilter({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      height: 44,
      child: ElevatedButton(
        onPressed: onTap,
        style: ElevatedButton.styleFrom(
          backgroundColor: selected ? AppColors.primary : AppColors.surface,
          foregroundColor: selected ? Colors.white : AppColors.primary,
          elevation: selected ? 2 : 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(
              color: AppColors.primary.withValues(alpha: selected ? 0 : 0.32),
            ),
          ),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }

  Widget _buildCard(_RiwayatItem item) {
    final Color statusColor = _statusColor(item.status);
    final String subtitle = item.alasan.isNotEmpty ? item.alasan : item.waktu;
    final String ditujukanKe = item.tujuan.isNotEmpty ? item.tujuan : '-';
    final String dateLabel = item.urutan.millisecondsSinceEpoch > 0
        ? RiwayatDetailScreen.formatDate(item.urutan.toIso8601String())
        : '-';
    final bool bisaLihatAlasan =
        AppSession.isHr || AppSession.isLeader || AppSession.isSuperAdmin;
    return _CutiEnvelopeCard(
      item: item,
      dateLabel: dateLabel,
      statusColor: statusColor,
      subtitle: subtitle,
      ditujukanKe: ditujukanKe,
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => RiwayatDetailScreen(
              title: item.judul,
              category: item.jenis,
              dateLabel: dateLabel,
              statusLabel: item.status,
              statusColor: statusColor,
              author: 'Ditujukan ke $ditujukanKe',
              authorIcon: Icons.person_outline_rounded,
              showStatusBadge: false,
              processStatus: item.status,
              processReason: item.catatan,
              processSubmissionTime: item.waktu,
              processLeaderName: item.tujuan,
              processApproverName: item.approvedByName,
              applicantReason: item.alasan,
              showApplicantReason: bisaLihatAlasan,
              items: const <RiwayatDetailItem>[],
            ),
          ),
        );
      },
    );
  }
}

class _RiwayatItem {
  const _RiwayatItem({
    required this.jenis,
    required this.judul,
    required this.status,
    required this.waktu,
    required this.keterangan,
    required this.alasan,
    required this.tujuan,
    required this.keputusan,
    required this.catatan,
    required this.urutan,
    this.approvedByName = '',
    this.kategoriCuti = '',
    this.jamCuti = '',
  });

  final String jenis;
  final String judul;
  final String status;
  final String waktu;
  final String keterangan;
  final String alasan;
  final String tujuan;
  final String keputusan;
  final String approvedByName;
  final String catatan;
  final DateTime urutan;
  final String kategoriCuti;
  final String jamCuti;
}

class _CutiEnvelopeCard extends StatelessWidget {
  const _CutiEnvelopeCard({
    required this.item,
    required this.dateLabel,
    required this.statusColor,
    required this.subtitle,
    required this.ditujukanKe,
    required this.onTap,
  });

  final _RiwayatItem item;
  final String dateLabel;
  final Color statusColor;
  final String subtitle;
  final String ditujukanKe;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bool isCuti = item.jenis == 'Cuti';
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(3),
            border: Border.all(color: AppColors.border),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 12,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Column(
            children: <Widget>[
              SizedBox(
                height: 34,
                child: Stack(
                  children: <Widget>[
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _CutiFlapPainter(color: statusColor),
                      ),
                    ),
                    Positioned(
                      left: 14,
                      top: 9,
                      child: Row(
                        children: <Widget>[
                          Icon(
                            isCuti
                                ? Icons.event_available_outlined
                                : Icons.badge_outlined,
                            size: 13,
                            color: statusColor,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            item.jenis.toUpperCase(),
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.6,
                              color: statusColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Positioned(
                      right: 14,
                      top: 9,
                      child: Text(
                        dateLabel,
                        style: const TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      item.judul,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        height: 1.3,
                        letterSpacing: -0.3,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      item.waktu,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    if (subtitle.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 8),
                      Text(
                        'Alasan: $subtitle',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          height: 1.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                    if (item.kategoriCuti.isNotEmpty &&
                        item.kategoriCuti != '-') ...<Widget>[
                      const SizedBox(height: 5),
                      Text(
                        'Kategori: ${item.kategoriCuti}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                    if (item.jamCuti.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 5),
                      Text(
                        'Jam: ${item.jamCuti}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Row(
                      children: <Widget>[
                        const Icon(
                          Icons.person_outline_rounded,
                          size: 13,
                          color: AppColors.textSecondary,
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            'Ditujukan ke: $ditujukanKe',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (item.keputusan.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 6),
                      Text(
                        item.keputusan,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: statusColor,
                        ),
                      ),
                    ],
                    if (item.catatan.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 6),
                      Text(
                        'Catatan: ${item.catatan}',
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          height: 1.45,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    const Divider(height: 1, color: AppColors.border),
                    const SizedBox(height: 8),
                    const Row(
                      children: <Widget>[
                        Text(
                          'BUKA SURAT',
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.2,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Spacer(),
                        Icon(
                          Icons.arrow_forward_rounded,
                          size: 14,
                          color: AppColors.textPrimary,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CutiFlapPainter extends CustomPainter {
  const _CutiFlapPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final Path flap = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width / 2, 24)
      ..lineTo(size.width, 0)
      ..close();
    canvas.drawPath(flap, Paint()..color = color.withValues(alpha: 0.06));
    final Paint line = Paint()
      ..color = color.withValues(alpha: 0.20)
      ..strokeWidth = 1.1
      ..style = PaintingStyle.stroke;
    canvas.drawLine(Offset.zero, Offset(size.width / 2, 24), line);
    canvas.drawLine(Offset(size.width, 0), Offset(size.width / 2, 24), line);
  }

  @override
  bool shouldRepaint(_CutiFlapPainter oldDelegate) =>
      oldDelegate.color != color;
}
