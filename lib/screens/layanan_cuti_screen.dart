import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../widgets/glass_app_bar.dart';

import '../services/app_session.dart';
import '../services/cuti_refresh.dart';
import '../services/holidays_service.dart';
import '../services/izin_keluar_service.dart';
import '../services/kuota_cuti_log_service.dart';
import '../services/leave_balance.dart';
import '../services/leave_leader_service.dart';
import '../services/riwayat_cuti_service.dart';
import '../theme/app_theme.dart';
import '../widgets/riwayat_cuti_izin_keluar.dart';
import '../widgets/riwayat_cuti_paginated.dart';
import '../widgets/section_card.dart';
import 'cuti_screen.dart';
import 'izin_keluar_screen.dart';
import 'personal_cuti_izin_history_screen.dart';
import '../widgets/app_refresh_indicator.dart';

class LayananCutiScreen extends StatefulWidget {
  const LayananCutiScreen({
    super.key,
    this.cutiLoader,
    this.izinLoader,
    this.holidayLoader,
    this.logLoader,
    this.pageLoader,
    this.quotaLoader,
    this.httpClient,
  });

  final Future<List<RiwayatCutiItem>> Function()? cutiLoader;
  final Future<List<IzinKeluarItem>> Function()? izinLoader;
  final Future<List<HolidayItem>> Function()? holidayLoader;
  final Future<List<KuotaCutiLogItem>> Function()? logLoader;
  final RiwayatCutiPageLoader? pageLoader;
  final Future<MyLeaveQuota?> Function()? quotaLoader;
  final http.Client? httpClient;

  @override
  State<LayananCutiScreen> createState() => _LayananCutiScreenState();
}

class _LayananCutiScreenState extends State<LayananCutiScreen> {
  List<LeaveLeader> _leaders = const <LeaveLeader>[];
  List<HolidayItem> _holidays = const <HolidayItem>[];
  bool _isLoading = true;
  bool _isHolidayLoading = true;
  String? _error;
  List<KuotaCutiLogItem> _log = const <KuotaCutiLogItem>[];
  bool _isLogLoading = true;
  String? _logError;
  MyLeaveQuota? _quota;
  bool _isQuotaLoading = true;
  final ScrollController _logScrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    LeaveBalanceService.quotaRevision.addListener(_onQuotaRevision);
    LeaveLeaderService.revision.addListener(_onLeadersChanged);
    _fetchLeaders();
    _fetchHolidays();
    _fetchLog();
    _fetchQuota();
  }

  @override
  void dispose() {
    LeaveBalanceService.quotaRevision.removeListener(_onQuotaRevision);
    LeaveLeaderService.revision.removeListener(_onLeadersChanged);
    _logScrollController.dispose();
    super.dispose();
  }

  void _onLeadersChanged() {
    if (mounted) _fetchLeaders();
  }

  void _onQuotaRevision() => _fetchQuota();

  Future<void> _fetchQuota() async {
    if (!mounted) return;
    setState(() => _isQuotaLoading = true);
    try {
      final MyLeaveQuota? quota = widget.quotaLoader != null
          ? await widget.quotaLoader!()
          : await LeaveBalanceService.fetchMine(client: widget.httpClient);
      if (!mounted) return;
      setState(() {
        _quota = quota;
        _isQuotaLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isQuotaLoading = false);
    }
  }

  String get _namaKaryawan {
    final String dariApi = (_quota?.namaLengkap ?? '').trim();
    if (dariApi.isNotEmpty) return dariApi;
    final String dariSesi = (AppSession.name ?? '').trim();
    if (dariSesi.isNotEmpty) return dariSesi;
    final String dariUsername = (AppSession.username ?? '').trim();
    return dariUsername.isEmpty ? '-' : dariUsername;
  }

  String get _kuotaLabel {
    final double? sisa =
        _quota?.remainingDays ?? LeaveBalanceService.lastQuota?.remainingDays;
    if (sisa == null) return 'Belum tersedia';
    return MyLeaveQuota.formatHari(sisa);
  }

  Future<void> _fetchLog() async {
    if (!mounted) return;
    setState(() {
      _isLogLoading = true;
      _logError = null;
    });
    try {
      final List<KuotaCutiLogItem> items = widget.logLoader != null
          ? await widget.logLoader!()
          : await KuotaCutiLogService.fetch(
              client: widget.httpClient,
              employeeId: await AppSession.currentEmployeeId(),
            );
      final List<KuotaCutiLogItem> terurut = List<KuotaCutiLogItem>.from(items)
        ..sort(
          (KuotaCutiLogItem a, KuotaCutiLogItem b) =>
              _urutanLog(b).compareTo(_urutanLog(a)),
        );
      if (!mounted) return;
      setState(() {
        _log = terurut;
        _isLogLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _logError = 'Gagal memuat log perubahan kuota cuti';
        _isLogLoading = false;
      });
    }
  }

  static DateTime _urutanLog(KuotaCutiLogItem item) =>
      DateTime.tryParse(item.tanggal.trim()) ??
      DateTime.fromMillisecondsSinceEpoch(0);

  Future<void> _fetchLeaders() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final LeaveLeadersResult result = await LeaveLeaderService.fetch(
        includeEligible: false,
        client: widget.httpClient,
      );
      if (!mounted) return;
      setState(() {
        _leaders = result.leaders;
        _isLoading = false;
      });
    } on LeaveLeaderException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Gagal terhubung ke server';
        _isLoading = false;
      });
    }
  }

  Future<void> _fetchHolidays() async {
    if (!mounted) return;
    setState(() {
      _isHolidayLoading = true;
    });
    try {
      final List<HolidayItem> items = widget.holidayLoader != null
          ? await widget.holidayLoader!()
          : await HolidayService.fetchUpcoming(client: widget.httpClient);
      if (!mounted) return;
      setState(() {
        _holidays = items;
        _isHolidayLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _holidays = const <HolidayItem>[];
        _isHolidayLoading = false;
      });
    }
  }

  List<HolidayItem> get _upcomingHolidays {
    final DateTime now = DateTime.now();
    final DateTime today = DateTime(now.year, now.month, now.day);
    final List<HolidayItem> upcoming = _holidays.where((HolidayItem item) {
      final DateTime? date = item.dateTime;
      return date != null && !date.isBefore(today);
    }).toList()..sort(HolidayItem.compareByDate);
    return upcoming.take(4).toList();
  }

  Future<void> _onRefresh() async {
    await Future.wait<void>(<Future<void>>[
      _fetchLeaders(),
      _fetchHolidays(),
      _fetchLog(),
      _fetchQuota(),
    ]);
    CutiRefresh.notify();
    await Future<void>.delayed(const Duration(milliseconds: 200));
  }

  Widget _buildLeaderCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'SLT Pemberi Izin Cuti',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              SizedBox(height: 2),
              Text(
                'Senior Leadership Team',
                style: TextStyle(fontSize: 10, color: AppColors.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Divider(
            height: 1,
            thickness: 0.5,
            color: AppColors.border.withValues(alpha: 0.5),
          ),
          if (_isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            )
          else if (_error != null)
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    _error!,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: _fetchLeaders,
                  child: const Text('Coba lagi'),
                ),
              ],
            )
          else if (_leaders.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'Belum ada SLT terdaftar.',
                style: TextStyle(
                  fontSize: 11.5,
                  color: AppColors.textSecondary,
                ),
              ),
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                horizontalMargin: 0,
                columnSpacing: 12,
                headingRowColor: WidgetStateProperty.all<Color>(
                  AppColors.field,
                ),
                columns: const <DataColumn>[
                  DataColumn(
                    label: Text('No'),
                    columnWidth: FixedColumnWidth(44),
                  ),
                  DataColumn(
                    label: Text('Nama SLT'),
                    columnWidth: FixedColumnWidth(170),
                  ),
                  DataColumn(
                    label: Text('Jabatan'),
                    columnWidth: FixedColumnWidth(170),
                  ),
                ],
                rows: _leaders
                    .asMap()
                    .entries
                    .map(
                      (MapEntry<int, LeaveLeader> e) => DataRow(
                        cells: <DataCell>[
                          DataCell(
                            Text(
                              '${e.key + 1}',
                              style: const TextStyle(fontSize: 11.5),
                            ),
                          ),
                          DataCell(
                            Text(
                              e.value.nama,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          DataCell(
                            Text(
                              e.value.jabatan.isEmpty ? '-' : e.value.jabatan,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 11.5),
                            ),
                          ),
                        ],
                      ),
                    )
                    .toList(),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildHolidayCard() {
    final List<HolidayItem> upcoming = _upcomingHolidays;
    return SectionCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            'Hari Libur Terdekat',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          if (_isHolidayLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 18),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (upcoming.isEmpty)
            const Text(
              'Belum ada hari libur nasional terdekat.',
              style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
            )
          else
            ...upcoming.map(
              (HolidayItem item) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  children: <Widget>[
                    Icon(
                      Icons.event_available_outlined,
                      size: 18,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            item.title,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            item.tanggalIndonesia,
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
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildAccountQuotaCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: <Widget>[
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Icon(
              Icons.person_outline_rounded,
              size: 21,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text(
                  'Nama Karyawan',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _namaKaryawan,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                const Text(
                  'Sisa Kuota Cuti',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 4),
                if (_isQuotaLoading)
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else
                  Text(
                    _kuotaLabel,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLogCard() {
    final bool showScroll =
        !_isLogLoading && _logError == null && _log.length > 1;
    return SectionCard(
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
              const Expanded(
                child: Text(
                  'Log Perubahan Kuota Cuti',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              IconButton(
                onPressed: _fetchLog,
                tooltip: 'Muat ulang log kuota',
                icon: const Icon(Icons.refresh_rounded, size: 18),
                color: AppColors.primary,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (_isLogLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_logError != null)
            Column(
              children: <Widget>[
                Text(
                  _logError!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textSecondary,
                  ),
                ),
                TextButton.icon(
                  onPressed: _fetchLog,
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: const Text('Coba lagi'),
                ),
              ],
            )
          else if (_log.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Text(
                'Belum ada log perubahan kuota cuti',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12.5,
                  color: AppColors.textSecondary,
                ),
              ),
            )
          else if (showScroll)
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 280),
              child: Scrollbar(
                controller: _logScrollController,
                thumbVisibility: true,
                child: ListView.separated(
                  controller: _logScrollController,
                  primary: false,
                  shrinkWrap: true,
                  padding: EdgeInsets.zero,
                  itemCount: _log.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (BuildContext context, int index) =>
                      _buildLogItem(_log[index]),
                ),
              ),
            )
          else
            _buildLogItem(_log.first),
        ],
      ),
    );
  }

  Widget _buildLogItem(KuotaCutiLogItem item) {
    final Color warna = item.isTambah ? AppColors.success : AppColors.danger;
    final String badge = '${item.isTambah ? '+' : '-'}${item.days} Hari';
    final String nama = item.employeeName.isNotEmpty
        ? item.employeeName
        : 'Karyawan';
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.field,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Text(
                  nama,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: warna.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  badge,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: warna,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              'Alasan: ${item.reason}',
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              const Icon(
                Icons.person_outline_rounded,
                size: 13,
                color: AppColors.textSecondary,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  item.hrName.isEmpty ? 'Oleh: -' : 'Oleh: ${item.hrName}',
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              const Icon(
                Icons.schedule_rounded,
                size: 13,
                color: AppColors.textSecondary,
              ),
              const SizedBox(width: 4),
              Text(
                _formatWaktuLog(item.tanggal),
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static String _formatWaktuLog(String value) {
    final String trimmed = value.trim();
    if (trimmed.isEmpty || trimmed == '-') return '-';
    final DateTime? parsed = DateTime.tryParse(trimmed);
    if (parsed == null) return trimmed;
    final String day = parsed.day.toString().padLeft(2, '0');
    final String month = parsed.month.toString().padLeft(2, '0');
    final String jam =
        '${parsed.hour.toString().padLeft(2, '0')}:${parsed.minute.toString().padLeft(2, '0')}';
    return '$day/$month/${parsed.year} $jam';
  }

  Widget _buildActionCard({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return Card(
      margin: EdgeInsets.zero,
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Icon(icon, size: 28, color: AppColors.primary),
              const SizedBox(height: 8),
              Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const GlassAppBar(
        title: Text('Cuti & Izin Keluar'),
        showBackButton: false,
      ),
      body: SafeArea(
        child: AppRefreshIndicator(
          onRefresh: _onRefresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
            children: <Widget>[
              _buildLeaderCard(),
              const SizedBox(height: 12),
              _buildHolidayCard(),
              const SizedBox(height: 12),
              _buildLogCard(),
              const SizedBox(height: 12),
              _buildAccountQuotaCard(),
              const SizedBox(height: 16),
              Row(
                children: <Widget>[
                  Expanded(
                    child: _buildActionCard(
                      icon: Icons.calendar_month_outlined,
                      label: 'Pengajuan Cuti',
                      onTap: () async {
                        await Navigator.of(context).push<void>(
                          MaterialPageRoute<void>(
                            builder: (_) => const CutiScreen(),
                          ),
                        );
                        if (!mounted) return;
                        await _fetchQuota();
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildActionCard(
                      icon: Icons.exit_to_app_rounded,
                      label: 'Izin Keluar',
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => const IzinKeluarScreen(),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              const Text(
                'Riwayat Cuti & Izin Keluar',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              RiwayatCutiIzinKeluar(
                cutiLoader: widget.cutiLoader,
                izinLoader: widget.izinLoader,
                maksItem: 3,
                onHistory: () {
                  Navigator.of(context).push<void>(
                    MaterialPageRoute<void>(
                      builder: (_) => PersonalCutiIzinHistoryScreen(
                        cutiLoader: widget.cutiLoader,
                        izinLoader: widget.izinLoader,
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
