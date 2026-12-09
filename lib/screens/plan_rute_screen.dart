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
            : 'Gagal memuat Plan Rute. Periksa koneksi lalu coba lagi.';
        _isLoading = false;
      });
    }
  }

  List<PlanRuteItem> get _terfilter {
    final String q = _query.trim().toLowerCase();
    if (q.isEmpty) return _items;
    return _items
        .where(
          (PlanRuteItem item) =>
              item.judul.toLowerCase().contains(q) ||
              item.alamat.toLowerCase().contains(q) ||
              item.createdBy.toLowerCase().contains(q),
        )
        .toList();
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

  Future<void> _bukaForm({PlanRuteItem? item}) async {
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
        isHr: _isHr,
        createdBy: item != null && item.createdBy.isNotEmpty
            ? item.createdBy
            : _namaSesi,
        onSave: ({
          int? id,
          required String judul,
          required String tanggal,
          required String alamat,
        }) {
          if (widget.saver != null) {
            return widget.saver!(
              id: id,
              judul: judul,
              tanggal: tanggal,
              alamat: alamat,
            );
          }
          return PlanRuteService.simpan(
            id: id,
            judul: judul,
            tanggal: tanggal,
            alamat: alamat,
            client: widget.httpClient,
          );
        },
      ),
    );
    if (tersimpan == true && mounted) {
      AppToast.success(
        item == null ? 'Plan Rute berhasil dibuat.' : 'Plan Rute diperbarui.',
      );
      await _muat();
    }
  }

  Future<void> _hapus(PlanRuteItem item) async {
    final bool? yakin = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Hapus Plan Rute?'),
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
      AppToast.success('Plan Rute dihapus.');
      await _muat();
    } catch (e) {
      if (!mounted) return;
      final String pesan = e.toString().replaceFirst('Exception: ', '').trim();
      AppToast.error(pesan.isEmpty ? 'Gagal menghapus Plan Rute.' : pesan);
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
      appBar: const GlassAppBar(title: Text('Plan Rute')),
      floatingActionButton: FloatingActionButton.extended(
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
              if (_isHr) ...<Widget>[
                const SizedBox(height: 14),
                TextField(
                  onChanged: (String value) => setState(() => _query = value),
                  decoration: InputDecoration(
                    hintText: 'Cari nama, judul, atau alamat...',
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
              ],
              const SizedBox(height: 18),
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
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '${tampil.length} agenda',
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primary,
                      ),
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
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: <Color>[Color(0xFF6C4DFF), Color(0xFF3B82F6)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.25),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        children: <Widget>[
          Positioned(
            right: -16,
            top: -20,
            child: Icon(
              Icons.route_rounded,
              size: 120,
              color: Colors.white.withValues(alpha: 0.12),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.25),
                      ),
                    ),
                    child: const Icon(
                      Icons.map_outlined,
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
                          'Plan Rute',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                            letterSpacing: -0.3,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _isHr
                              ? 'Agenda perjalanan seluruh karyawan'
                              : 'Agenda catatan perjalanan Anda',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: Colors.white.withValues(alpha: 0.84),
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
                  _headerStat('${_items.length}', 'Total agenda'),
                  Container(
                    width: 1,
                    height: 28,
                    margin: const EdgeInsets.symmetric(horizontal: 16),
                    color: Colors.white.withValues(alpha: 0.25),
                  ),
                  _headerStat('$_jumlahBulanIni', 'Bulan ini'),
                  Container(
                    width: 1,
                    height: 28,
                    margin: const EdgeInsets.symmetric(horizontal: 16),
                    color: Colors.white.withValues(alpha: 0.25),
                  ),
                  _headerStat(_isHr ? 'HR' : 'Pribadi', 'Akses'),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _headerStat(String value, String label) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w900,
              color: Colors.white,
              height: 1,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              color: Colors.white.withValues(alpha: 0.78),
            ),
          ),
        ],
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
              padding: EdgeInsets.only(bottom: last ? 0 : 14),
              child: _card(item),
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

  Widget _card(PlanRuteItem item) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 6, 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 8),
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
              PopupMenuButton<String>(
                tooltip: 'Aksi plan',
                icon: const Icon(
                  Icons.more_horiz_rounded,
                  color: AppColors.textSecondary,
                ),
                onSelected: (String value) {
                  if (value == 'edit') {
                    _bukaForm(item: item);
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
          const SizedBox(height: 9),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              _chip(Icons.event_outlined, _formatTanggal(item.tanggalDate)),
              if (_isHr && item.createdBy.isNotEmpty)
                _chip(Icons.person_outline_rounded, item.createdBy),
            ],
          ),
        ],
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
            _query.isEmpty ? 'Belum ada Plan Rute' : 'Tidak ditemukan',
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
            _error ?? 'Gagal memuat Plan Rute.',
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
  });

  final PlanRuteItem? item;
  final bool isHr;
  final String createdBy;
  final PlanRuteSaver onSave;

  @override
  State<_PlanFormSheet> createState() => _PlanFormSheetState();
}

class _PlanFormSheetState extends State<_PlanFormSheet> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _judul;
  late final TextEditingController _alamat;
  late DateTime _tanggal;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _judul = TextEditingController(text: widget.item?.judul ?? '');
    _alamat = TextEditingController(text: widget.item?.alamat ?? '');
    _tanggal = widget.item?.tanggalDate ?? DateTime.now();
  }

  @override
  void dispose() {
    _judul.dispose();
    _alamat.dispose();
    super.dispose();
  }

  String get _tanggalString =>
      '${_tanggal.year.toString().padLeft(4, '0')}-'
      '${_tanggal.month.toString().padLeft(2, '0')}-'
      '${_tanggal.day.toString().padLeft(2, '0')}';

  Future<void> _pilihTanggal() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _tanggal,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) setState(() => _tanggal = picked);
  }

  Future<void> _simpan() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _isSaving = true);
    try {
      await widget.onSave(
        id: widget.item?.id,
        judul: _judul.text,
        tanggal: _tanggalString,
        alamat: _alamat.text,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      final String pesan = e.toString().replaceFirst('Exception: ', '').trim();
      AppToast.error(pesan.isEmpty ? 'Gagal menyimpan Plan Rute.' : pesan);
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
              InkWell(
                onTap: _pilihTanggal,
                borderRadius: BorderRadius.circular(14),
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Tanggal',
                    prefixIcon: Icon(Icons.event_outlined),
                    suffixIcon: Icon(Icons.expand_more_rounded),
                  ),
                  child: Text(
                    '${_tanggal.day} ${_PlanRuteScreenState._bulan[_tanggal.month - 1]} ${_tanggal.year}',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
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
