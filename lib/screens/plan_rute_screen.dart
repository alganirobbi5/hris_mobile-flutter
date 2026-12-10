import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../services/app_session.dart';
import '../services/plan_rute_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_refresh_indicator.dart';
import '../widgets/app_toast.dart';
import '../widgets/glass_app_bar.dart';
import '../widgets/primary_button.dart';

typedef PlanRuteLoader = Future<PlanRuteResult> Function();
typedef PlanRuteSaver = Future<void> Function({
  int? id,
  required String judul,
  required String tanggal,
  required String alamat,
  required String deskripsi,
  String? editReason,
});
typedef PlanRuteDeleter = Future<void> Function(int id);

class PlanRuteScreen extends StatefulWidget {
  const PlanRuteScreen({
    super.key,
    this.httpClient,
    this.loader,
    this.saver,
    this.deleter,
  });

  final http.Client? httpClient;
  final PlanRuteLoader? loader;
  final PlanRuteSaver? saver;
  final PlanRuteDeleter? deleter;

  @override
  State<PlanRuteScreen> createState() => _PlanRuteScreenState();
}

class _PlanRuteScreenState extends State<PlanRuteScreen> {
  List<PlanRuteItem> _items = const <PlanRuteItem>[];
  bool _isHr = AppSession.isHr;
  bool _isLoading = true;
  String? _error;
  String _query = '';
  bool _terbaruDulu = true;


  @override
  void initState() {
    super.initState();
    _isHr = AppSession.isHr;
    _muat();
  }

  Future<void> _muat() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }
    try {
      final PlanRuteResult hasil = widget.loader != null
          ? await widget.loader!()
          : await PlanRuteService.fetch(client: widget.httpClient);
      if (!mounted) return;
      setState(() {
        _items = hasil.items;
        _isHr = hasil.isHr || AppSession.isHr;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is PlanRuteException
            ? e.message
            : 'Gagal memuat Route Plan. Periksa koneksi lalu coba lagi.';
        _isLoading = false;
      });
    }
  }

  List<PlanRuteItem> get _terfilter {
    final String q = _query.trim().toLowerCase();
    final List<PlanRuteItem> hasil = _items.where((PlanRuteItem item) {
      if (q.isEmpty) return true;
      return item.judul.toLowerCase().contains(q) ||
          item.alamat.toLowerCase().contains(q) ||
          item.createdBy.toLowerCase().contains(q);
    }).toList();
    hasil.sort((PlanRuteItem a, PlanRuteItem b) {
      final int banding = (a.tanggalDate ?? DateTime(1970))
          .compareTo(b.tanggalDate ?? DateTime(1970));
      return _terbaruDulu ? -banding : banding;
    });
    return hasil;
  }

  int get _jumlahBulanIni {
    final DateTime now = DateTime.now();
    return _items.where((PlanRuteItem item) {
      final DateTime? tanggal = item.tanggalDate;
      return tanggal != null &&
          tanggal.month == now.month &&
          tanggal.year == now.year;
    }).length;
  }

  String get _namaSesi {
    final String nama = AppSession.getName()?.trim() ?? '';
    if (nama.isNotEmpty) return nama;
    final String username = AppSession.getUsername()?.trim() ?? '';
    return username.isEmpty ? 'HR' : username;
  }

  Future<void> _editPlan(PlanRuteItem item) async {
    final String? alasan = await _mintaAlasanEdit();
    if (alasan == null || !mounted) return;
    await _bukaForm(item: item, editReason: alasan);
  }

  Future<String?> _mintaAlasanEdit() {
    return showDialog<String>(
      context: context,
      builder: (BuildContext ctx) => const _AlasanEditDialog(),
    );
  }

  Future<void> _bukaForm({PlanRuteItem? item, String? editReason}) async {
    final bool? tersimpan = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _PlanFormSheet(
        item: item,
        editReason: editReason,
        isHr: _isHr,
        createdBy: item != null && item.createdBy.isNotEmpty
            ? item.createdBy
            : _namaSesi,
        onSave: ({
          int? id,
          required String judul,
          required String tanggal,
          required String alamat,
          required String deskripsi,
          String? editReason,
        }) {
          if (widget.saver != null) {
            return widget.saver!(
              id: id,
              judul: judul,
              tanggal: tanggal,
              alamat: alamat,
              deskripsi: deskripsi,
              editReason: editReason,
            );
          }
          return PlanRuteService.simpan(
            id: id,
            judul: judul,
            tanggal: tanggal,
            alamat: alamat,
            deskripsi: deskripsi,
            editReason: editReason,
            client: widget.httpClient,
          );
        },
      ),
    );
    if (tersimpan == true && mounted) {
      AppToast.success(
        item == null ? 'Route Plan berhasil dibuat.' : 'Route Plan diperbarui.',
      );
      await _muat();
    }
  }

  Future<void> _bukaDetail(PlanRuteItem item) async {
    final String? aksi = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _PlanDetailSheet(item: item, isHr: _isHr),
    );
    if (!mounted || aksi == null) return;
    if (aksi == 'edit') {
      await _editPlan(item);
    } else if (aksi == 'hapus') {
      await _hapus(item);
    }
  }

  Future<void> _hapus(PlanRuteItem item) async {
    final bool? yakin = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Hapus Route Plan?'),
        content: Text('"${item.judul}" akan dihapus permanen.'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (yakin != true || !mounted) return;
    try {
      if (widget.deleter != null) {
        await widget.deleter!(item.id);
      } else {
        await PlanRuteService.hapus(item.id, client: widget.httpClient);
      }
      if (!mounted) return;
      AppToast.success('Route Plan dihapus.');
      await _muat();
    } catch (e) {
      if (!mounted) return;
      final String pesan = e.toString().replaceFirst('Exception: ', '').trim();
      AppToast.error(pesan.isEmpty ? 'Gagal menghapus Route Plan.' : pesan);
    }
  }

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

  String _formatTanggal(DateTime? date) {
    if (date == null) return '-';
    return '${date.day} ${_bulan[date.month - 1]} ${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final List<PlanRuteItem> tampil = _terfilter;
    return Scaffold(
      appBar: const GlassAppBar(title: Text('Route Plan')),
      floatingActionButton: _isHr
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _bukaForm(),
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_road_rounded),
              label: const Text(
                'Buat Plan',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
      body: SafeArea(
        top: false,
        child: AppRefreshIndicator(
          onRefresh: _muat,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 120),
            children: <Widget>[
              _header(),
              const SizedBox(height: 10),
              _filterBar(),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Text(
                    _isHr ? 'Semua Agenda' : 'Agenda Saya',
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (_isLoading)
                _skeleton()
              else if (_error != null)
                _errorState()
              else if (tampil.isEmpty)
                _emptyState()
              else
                ...List<Widget>.generate(
                  tampil.length,
                  (int index) => _timelineItem(
                    tampil[index],
                    index,
                    tampil.length,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header() {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFF),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.16)),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.08),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        gradient: AppColors.primaryGradient,
                        borderRadius: BorderRadius.circular(13),
                        boxShadow: <BoxShadow>[
                          BoxShadow(
                            color: AppColors.primary.withValues(alpha: 0.28),
                            blurRadius: 12,
                            offset: const Offset(0, 5),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.route_rounded,
                        color: Colors.white,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          const Text(
                            'Route Plan',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              color: AppColors.textPrimary,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _isHr
                                ? 'Agenda perjalanan seluruh karyawan'
                                : 'Agenda catatan perjalanan Anda',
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
                const SizedBox(height: 16),
                Row(
                  children: <Widget>[
                    _statPill(
                      Icons.event_note_rounded,
                      '${_items.length}',
                      'Agenda',
                    ),
                    const SizedBox(width: 8),
                    _statPill(
                      Icons.calendar_month_rounded,
                      '$_jumlahBulanIni',
                      'Bulan ini',
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _statPill(IconData icon, String value, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 15, color: AppColors.primary),
          const SizedBox(width: 7),
          Text(
            value,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w900,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(
              fontSize: 10.5,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _filterBar() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        TextField(
          onChanged: (String value) => setState(() => _query = value),
          decoration: InputDecoration(
            hintText: _isHr
                ? 'Cari nama, judul, atau alamat...'
                : 'Cari judul atau alamat...',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: _query.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Bersihkan pencarian',
                    onPressed: () => setState(() => _query = ''),
                    icon: const Icon(Icons.close_rounded),
                  ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
            const Icon(
              Icons.sort_rounded,
              size: 16,
              color: AppColors.textSecondary,
            ),
            const SizedBox(width: 6),
            const Text(
              'Urutkan',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
            const Spacer(),
            _sortChip('Terbaru', Icons.south_rounded, true),
            const SizedBox(width: 6),
            _sortChip('Terlama', Icons.north_rounded, false),
          ],
        ),
      ],
    );
  }

  Widget _sortChip(String label, IconData icon, bool terbaru) {
    final bool selected = _terbaruDulu == terbaru;
    return GestureDetector(
      onTap: () => setState(() => _terbaruDulu = terbaru),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : AppColors.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected
                ? AppColors.primary
                : AppColors.primary.withValues(alpha: 0.25),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              icon,
              size: 12,
              color: selected ? Colors.white : AppColors.primary,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: selected ? Colors.white : AppColors.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
  Widget _timelineItem(PlanRuteItem item, int index, int total) {
    final bool last = index == total - 1;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SizedBox(
            width: 46,
            child: Column(
              children: <Widget>[
                _dateBadge(item.tanggalDate),
                if (!last)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      color: AppColors.border,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: last ? 0 : 6),
              child: _card(item, index: index),
            ),
          ),
        ],
      ),
    );
  }

  Widget _dateBadge(DateTime? date) {
    return Container(
      width: 46,
      height: 50,
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.22)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Text(
            date == null ? '-' : '${date.day}',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w900,
              color: AppColors.primary,
              height: 1,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            date == null ? '' : _bulan[date.month - 1],
            style: const TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w700,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _card(PlanRuteItem item, {int index = 0}) {
    final Color pinColor = <Color>[
      AppColors.primary,
      AppColors.blue,
      AppColors.warning,
    ][index % 3];
    final Color warnaKertas = <Color>[
      AppColors.surface,
      const Color(0xFFF8F7FF),
      const Color(0xFFF5FAFF),
      const Color(0xFFFFFBF3),
    ][index % 4];
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Transform.rotate(
        angle: (index.isEven ? -1 : 1) * 0.006,
        child: Stack(
          clipBehavior: Clip.none,
          children: <Widget>[
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => _bukaDetail(item),
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(14, 17, 14, 12),
                  decoration: BoxDecoration(
                    color: warnaKertas,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.border),
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: AppColors.textPrimary.withValues(alpha: 0.07),
                        blurRadius: 14,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                item.judul,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.textPrimary,
                                  height: 1.3,
                                ),
                              ),
                            ),
                          ),
                          if (!_isHr)
                            PopupMenuButton<String>(
                            tooltip: 'Aksi plan',
                            icon: const Icon(
                              Icons.more_horiz_rounded,
                              color: AppColors.textSecondary,
                            ),
                            onSelected: (String value) {
                              if (value == 'edit') {
                                _editPlan(item);
                              } else {
                                _hapus(item);
                              }
                            },
                            itemBuilder: (_) => const <PopupMenuEntry<String>>[
                              PopupMenuItem<String>(
                                value: 'edit',
                                child: Row(
                                  children: <Widget>[
                                    Icon(Icons.edit_outlined, size: 18),
                                    SizedBox(width: 8),
                                    Text('Edit'),
                                  ],
                                ),
                              ),
                              PopupMenuItem<String>(
                                value: 'hapus',
                                child: Row(
                                  children: <Widget>[
                                    Icon(Icons.delete_outline_rounded, size: 18),
                                    SizedBox(width: 8),
                                    Text('Hapus'),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          const Icon(
                            Icons.place_outlined,
                            size: 14,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              item.alamat,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                height: 1.4,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (item.deskripsi.trim().isNotEmpty) ...<Widget>[
                        const SizedBox(height: 5),
                        Text(
                          item.deskripsi,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            height: 1.4,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                      const SizedBox(height: 9),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: <Widget>[
                          _chip(
                            Icons.event_outlined,
                            _formatTanggal(item.tanggalDate),
                          ),
                          if (_isHr && item.createdBy.isNotEmpty)
                            _chip(
                              Icons.person_outline_rounded,
                              item.createdBy,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              top: -7,
              left: 0,
              right: 0,
              child: Center(child: _Pin(color: pinColor)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.field,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 12, color: AppColors.textSecondary),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _skeleton() {
    return Column(
      children: <Widget>[
        for (int i = 0; i < 4; i++)
          Container(
            height: 96,
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: AppColors.field,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
          ),
      ],
    );
  }

  Widget _emptyState() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 38, horizontal: 22),
      decoration: BoxDecoration(
        color: AppColors.field,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: <Widget>[
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: AppColors.surface,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.border),
            ),
            child: const Icon(
              Icons.route_outlined,
              size: 27,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            _query.isEmpty ? 'Belum ada Route Plan' : 'Tidak ditemukan',
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            _query.isEmpty
                ? 'Buat agenda perjalanan pertama Anda dengan tombol Buat Plan.'
                : 'Coba kata kunci lain untuk mencari agenda.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 11.5,
              height: 1.5,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _errorState() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.danger.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.danger.withValues(alpha: 0.25)),
      ),
      child: Column(
        children: <Widget>[
          const Icon(
            Icons.cloud_off_rounded,
            color: AppColors.danger,
            size: 30,
          ),
          const SizedBox(height: 8),
          Text(
            _error ?? 'Gagal memuat Route Plan.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _muat,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Coba lagi'),
          ),
        ],
      ),
    );
  }
}

class _PlanFormSheet extends StatefulWidget {
  const _PlanFormSheet({
    required this.isHr,
    required this.createdBy,
    required this.onSave,
    this.item,
    this.editReason,
  });

  final PlanRuteItem? item;
  final String? editReason;
  final bool isHr;
  final String createdBy;
  final PlanRuteSaver onSave;

  @override
  State<_PlanFormSheet> createState() => _PlanFormSheetState();
}

class _PlanFormSheetState extends State<_PlanFormSheet> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _judul;
  late final TextEditingController _deskripsi;
  late final TextEditingController _alamat;
  late DateTime _tanggal;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _judul = TextEditingController(text: widget.item?.judul ?? '');
    _deskripsi =
        TextEditingController(text: widget.item?.deskripsi ?? '');
    _alamat = TextEditingController(text: widget.item?.alamat ?? '');
    _tanggal = widget.item?.tanggalDate ?? DateTime.now();
  }

  @override
  void dispose() {
    _judul.dispose();
    _deskripsi.dispose();
    _alamat.dispose();
    super.dispose();
  }

  String get _tanggalString =>
      '${_tanggal.year.toString().padLeft(4, '0')}-'
      '${_tanggal.month.toString().padLeft(2, '0')}-'
      '${_tanggal.day.toString().padLeft(2, '0')}';

  Future<void> _simpan() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _isSaving = true);
    try {
      await widget.onSave(
        id: widget.item?.id,
        judul: _judul.text,
        tanggal: _tanggalString,
        alamat: _alamat.text,
        deskripsi: _deskripsi.text,
        editReason: widget.editReason,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      final String pesan = e.toString().replaceFirst('Exception: ', '').trim();
      AppToast.error(pesan.isEmpty ? 'Gagal menyimpan Route Plan.' : pesan);
    }
  }

  @override
  Widget build(BuildContext context) {
    final String judul = widget.item == null ? 'Plan Baru' : 'Edit Plan';
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
        child: Form(
          key: _formKey,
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
                      Icons.route_rounded,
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
                          judul,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          'Isi agenda perjalanan dengan lengkap.',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              TextFormField(
                controller: _judul,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Nama / Judul Plan',
                  hintText: 'Contoh: Kunjungan klien Bandung',
                  prefixIcon: Icon(Icons.title_rounded),
                ),
                validator: (String? value) => (value ?? '').trim().isEmpty
                    ? 'Nama / judul plan wajib diisi'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _deskripsi,
                minLines: 2,
                maxLines: 5,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Deskripsi Plan',
                  hintText: 'Jelaskan maksud atau detail perjalanan',
                  prefixIcon: Icon(Icons.notes_rounded),
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _alamat,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Alamat',
                  hintText: 'Alamat atau lokasi tujuan',
                  prefixIcon: Icon(Icons.place_outlined),
                  alignLabelWithHint: true,
                ),
                validator: (String? value) => (value ?? '').trim().isEmpty
                    ? 'Alamat wajib diisi'
                    : null,
              ),
              if (widget.isHr) ...<Widget>[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.field,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: <Widget>[
                      const Icon(
                        Icons.person_outline_rounded,
                        size: 18,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            const Text(
                              'Dibuat oleh',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              widget.createdBy,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Text(
                          'Otomatis',
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 18),
              Row(
                children: <Widget>[
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _isSaving
                          ? null
                          : () => Navigator.of(context).pop(false),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(52),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: const Text('Batal'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: PrimaryButton(
                      label: 'Simpan Plan',
                      icon: Icons.check_rounded,
                      isLoading: _isSaving,
                      onPressed: _simpan,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlanDetailSheet extends StatelessWidget {
  const _PlanDetailSheet({required this.item, required this.isHr});

  final PlanRuteItem item;
  final bool isHr;

  String get _tanggalTeks {
    final DateTime? tanggal = item.tanggalDate;
    if (tanggal == null) return item.tanggal;
    return '${tanggal.day} '
        '${_PlanRuteScreenState._bulan[tanggal.month - 1]} ${tanggal.year}';
  }

  Widget _infoTile(IconData icon, String label, String value) {
    return Container(
      width: double.infinity,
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
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, size: 15, color: AppColors.primary),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  label.toUpperCase(),
                  style: const TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 12.5,
                    height: 1.4,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          Container(
            margin: const EdgeInsets.only(top: 14),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppColors.border),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: AppColors.textPrimary.withValues(alpha: 0.12),
                  blurRadius: 26,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.fromLTRB(20, 24, 10, 14),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: <Color>[
                        AppColors.primary.withValues(alpha: 0.10),
                        AppColors.surface,
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          const Expanded(
                            child: Text(
                              'ROUTE PLAN',
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 2,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Tutup',
                            onPressed: () => Navigator.of(context).pop(),
                            icon: const Icon(Icons.close_rounded),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Padding(
                        padding: const EdgeInsets.only(right: 10),
                        child: Text(
                          item.judul,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                            height: 1.25,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: AppColors.border),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Expanded(
                            child: _infoTile(
                              Icons.event_outlined,
                              'Tanggal',
                              _tanggalTeks,
                            ),
                          ),
                          if (isHr && item.createdBy.isNotEmpty) ...<Widget>[
                            const SizedBox(width: 10),
                            Expanded(
                              child: _infoTile(
                                Icons.person_outline_rounded,
                                'Dibuat oleh',
                                item.createdBy,
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 10),
                      _infoTile(Icons.place_outlined, 'Alamat', item.alamat),
                      if (item.deskripsi.trim().isNotEmpty) ...<Widget>[
                        const SizedBox(height: 10),
                        _infoTile(
                          Icons.notes_rounded,
                          'Deskripsi',
                          item.deskripsi,
                        ),
                      ],
                      if (item.createdAt.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 10),
                        _infoTile(
                          Icons.schedule_rounded,
                          'Dibuat pada',
                          item.createdAt,
                        ),
                      ],
                      if (!isHr) ...<Widget>[
                        const SizedBox(height: 16),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () =>
                                    Navigator.of(context).pop('hapus'),
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  size: 18,
                                ),
                                label: const Text('Hapus'),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.danger,
                                  side: BorderSide(
                                    color: AppColors.danger
                                        .withValues(alpha: 0.4),
                                  ),
                                  minimumSize: const Size.fromHeight(48),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: () =>
                                    Navigator.of(context).pop('edit'),
                                icon: const Icon(
                                  Icons.edit_outlined,
                                  size: 18,
                                ),
                                label: const Text('Edit'),
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size.fromHeight(48),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Center(
              child: _Pin(color: AppColors.primary, size: 18),
            ),
          ),
        ],
      ),
    );
  }
}

class _Pin extends StatelessWidget {
  const _Pin({required this.color, this.size = 18});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size * 1.5,
      child: CustomPaint(painter: _PinPainter(color)),
    );
  }
}

class _PinPainter extends CustomPainter {
  const _PinPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final double cx = size.width / 2;
    final double kepala = size.width * 0.66;
    final double pusatKepala = kepala / 2 + 1;
    final double ujung = size.height - 1;

    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx + 1, ujung - 1),
        width: kepala * 0.9,
        height: 3.2,
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.18),
    );

    final Path jarum = Path()
      ..moveTo(cx - 0.9, pusatKepala)
      ..lineTo(cx + 0.9, pusatKepala)
      ..lineTo(cx + 0.2, ujung)
      ..lineTo(cx - 0.2, ujung)
      ..close();
    canvas.drawPath(
      jarum,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Color(0xFF9AA3B2), Color(0xFF5B6472)],
        ).createShader(
          Rect.fromLTRB(cx - 1, pusatKepala, cx + 1, ujung),
        ),
    );

    final Rect rectKepala = Rect.fromCircle(
      center: Offset(cx, pusatKepala),
      radius: kepala / 2,
    );
    canvas.drawCircle(
      Offset(cx, pusatKepala),
      kepala / 2,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.4, -0.45),
          radius: 0.95,
          colors: <Color>[
            Colors.white,
            color.withValues(alpha: 0.9),
            color,
          ],
          stops: const <double>[0, 0.55, 1],
        ).createShader(rectKepala),
    );
    canvas.drawCircle(
      Offset(cx, pusatKepala),
      kepala / 2,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = Colors.black.withValues(alpha: 0.12),
    );
    canvas.drawCircle(
      Offset(cx - kepala * 0.17, pusatKepala - kepala * 0.18),
      kepala * 0.12,
      Paint()..color = Colors.white.withValues(alpha: 0.85),
    );
  }

  @override
  bool shouldRepaint(covariant _PinPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _AlasanEditDialog extends StatefulWidget {
  const _AlasanEditDialog();

  @override
  State<_AlasanEditDialog> createState() => _AlasanEditDialogState();
}

class _AlasanEditDialogState extends State<_AlasanEditDialog> {
  final TextEditingController _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _lanjut() {
    final String teks = _controller.text.trim();
    if (teks.isEmpty) {
      setState(() => _error = 'Alasan wajib diisi.');
      return;
    }
    Navigator.of(context).pop(teks);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text('Alasan Perubahan'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            'Alasan wajib diisi sebelum mengubah plan.',
            style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            autofocus: true,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: 'Alasan',
              hintText: 'Contoh: alamat diperbarui',
              errorText: _error,
            ),
          ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _lanjut,
          child: const Text('Lanjutkan'),
        ),
      ],
    );
  }
}