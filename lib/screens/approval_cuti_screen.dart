import 'dart:convert';

import 'package:flutter/material.dart';

import '../widgets/glass_app_bar.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

import '../config/api_config.dart';
import '../services/app_session.dart';
import '../services/cuti_approval_access.dart';
import '../services/cuti_kategori.dart';
import '../services/employee_request.dart';
import '../services/cuti_refresh.dart';
import '../services/izin_keluar_service.dart';
import '../services/leave_balance.dart';
import '../services/leave_leader_service.dart';
import '../services/karyawan_service.dart';
import '../services/karyawan_option_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_toast.dart';
import '../widgets/section_card.dart';
import '../widgets/status_badge.dart';
import '../widgets/app_refresh_indicator.dart';
import 'riwayat_detail_screen.dart';

class ApprovalCutiScreen extends StatefulWidget {
  const ApprovalCutiScreen({super.key, this.httpClient});

  final http.Client? httpClient;

  @override
  State<ApprovalCutiScreen> createState() => _ApprovalCutiScreenState();
}

class _ApprovalCutiScreenState extends State<ApprovalCutiScreen> {
  static String get _approveUrl => '${ApiConfig.baseUrl}/approve_cuti.php';

  bool _isLoading = true;
  String? _error;
  List<_PengajuanCuti> _pengajuan = const [];
  Map<int, Map<String, dynamic>> _karyawanById =
      const <int, Map<String, dynamic>>{};
  final Set<int> _processingIds = <int>{};
  String _filterStatus = 'all';
  bool _isHr = false;
  bool _isLeaveLeader = false;
  List<LeaveLeader> _leaders = const <LeaveLeader>[];
  List<EligibleLeaveUser> _eligibleUsers = const <EligibleLeaveUser>[];
  bool _isLoadingLeaders = true;
  List<IzinKeluarItem> _izinItems = const <IzinKeluarItem>[];
  bool _isLoadingIzin = true;
  String? _izinError;
  final Set<int> _processingIzinIds = <int>{};
  int _kategori = 0;
  late final http.Client _client;
  bool _ownsClient = false;

  int _bulanRingkasan = DateTime.now().month;
  int _tahunRingkasan = DateTime.now().year;

  @override
  void initState() {
    super.initState();
    _client = widget.httpClient ?? http.Client();
    _ownsClient = widget.httpClient == null;
    _refreshIdentity();
  }

  @override
  void dispose() {
    if (_ownsClient) _client.close();
    super.dispose();
  }

  String? get _scope {
    if (_isLeaveLeader) return 'leader';
    if (_isHr) return 'all';
    return null;
  }

  bool _isTargeted(int leaderUserId) =>
      leaderUserId == 0 || leaderUserId == AppSession.getUserId();

  List<_PengajuanCuti> _visiblePengajuan() {
    final List<_PengajuanCuti> items = _isLeaveLeader
        ? _pengajuan
            .where((_PengajuanCuti item) => _isTargeted(item.leaderUserId))
            .toList()
        : List<_PengajuanCuti>.from(_pengajuan);
    return _menungguDiAtas(items, (_PengajuanCuti item) => item.status);
  }

  List<IzinKeluarItem> _visibleIzin() {
    final List<IzinKeluarItem> items = _isLeaveLeader
        ? _izinItems
            .where((IzinKeluarItem item) => _isTargeted(item.leaderUserId))
            .toList()
        : List<IzinKeluarItem>.from(_izinItems);
    return _menungguDiAtas(items, (IzinKeluarItem item) => item.status);
  }

  /// Menaruh pengajuan berstatus menunggu di paling atas tanpa mengubah
  /// urutan relatif item lain.
  List<T> _menungguDiAtas<T>(
    List<T> items,
    String Function(T item) statusOf,
  ) {
    final List<MapEntry<int, T>> entries = items.asMap().entries.toList();
    entries.sort((MapEntry<int, T> a, MapEntry<int, T> b) {
      final bool aMenunggu = _statusCode(statusOf(a.value)) == 1;
      final bool bMenunggu = _statusCode(statusOf(b.value)) == 1;
      if (aMenunggu != bMenunggu) return aMenunggu ? -1 : 1;
      return a.key.compareTo(b.key);
    });
    return entries.map((MapEntry<int, T> entry) => entry.value).toList();
  }

  Future<void> _refreshIdentity() async {
    final String? role = await AppSession.resolveRole();
    await AppSession.resolveUserId();
    await AppSession.refreshFromMe(client: _client);
    if (!mounted) return;
    setState(() {
      _isHr = AppSession.isHrRole(role);
      _isLeaveLeader = AppSession.getLeaveLeaderFlag();
    });
    await Future.wait<void>(<Future<void>>[
      _fetchPengajuan(),
      _fetchLeaders(),
      _fetchIzinKeluar(),
    ]);
  }

  Future<void> _fetchLeaders() async {
    if (!mounted) return;
    setState(() => _isLoadingLeaders = true);
    try {
      final LeaveLeadersResult result = await LeaveLeaderService.fetch(
        includeEligible: _isHr,
        client: _client,
      );
      if (!mounted) return;
      setState(() {
        _leaders = result.leaders;
        _eligibleUsers = result.eligibleUsers;
        _isLoadingLeaders = false;
      });
    } on LeaveLeaderException catch (e) {
      if (!mounted) return;
      setState(() {
        _leaders = const <LeaveLeader>[];
        _eligibleUsers = const <EligibleLeaveUser>[];
        _isLoadingLeaders = false;
      });
      _showMessage(e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoadingLeaders = false;
      });
    }
  }

  Future<void> _fetchPengajuan() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final String? token = await AppSession.resolveToken();
      final List<Map<String, dynamic>> karyawan =
          await LeaveBalanceService.fetchEmployees(client: _client);
      if (!mounted) return;
      _karyawanById = <int, Map<String, dynamic>>{
        for (final Map<String, dynamic> item in karyawan)
          if (item['id'] is int) item['id'] as int: item,
      };

      final Uri laporanUri = EmployeeRequest.leaveReportUri(scope: _scope);
      final http.Response response = await _client
          .get(laporanUri, headers: ApiConfig.authHeaders(token))
          .timeout(const Duration(seconds: 20));

      if (!mounted) return;

      if (response.statusCode == 200) {
        setState(() {
          _pengajuan = _parsePengajuan(response.body);
          _isLoading = false;
        });
      } else {
        setState(() {
          _error = _apiErrorMessage(
            response,
            'Gagal memuat pengajuan cuti (HTTP ${response.statusCode}).',
          );
          _isLoading = false;
        });
      }
    } on FormatException {
      if (!mounted) return;
      setState(() {
        _error = 'Format data pengajuan cuti tidak valid.';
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

  List<_PengajuanCuti> _parsePengajuan(String body) {
    if (body.trim().isEmpty) return const [];

    final dynamic decoded = jsonDecode(body);
    dynamic rawData = decoded;

    if (decoded is Map<String, dynamic>) {
      rawData =
          decoded['data'] ??
          decoded['pengajuan'] ??
          decoded['result'] ??
          decoded['laporan_cuti'];
    }

    if (rawData is! List) return const [];

    return rawData
        .whereType<Map<String, dynamic>>()
        .map(_PengajuanCuti.fromJson)
        .map(_lengkapiKaryawan)
        .toList();
  }

  _PengajuanCuti _lengkapiKaryawan(_PengajuanCuti item) {
    final Map<String, dynamic>? karyawan = _karyawanById[item.employeeId];
    if (karyawan == null) return item;

    final String nama = (karyawan['name'] ?? '').toString().trim();
    final String nik = (karyawan['nik'] ?? '').toString().trim();
    return _PengajuanCuti(
      id: item.id,
      employeeName:
          item.employeeName.isEmpty || item.employeeName == 'Karyawan'
              ? (nama.isEmpty ? item.employeeName : nama)
              : item.employeeName,
      reason: item.reason,
      leaveFrom: item.leaveFrom,
      leaveTo: item.leaveTo,
      status: item.status,
      comment: item.comment,
      createdAt: item.createdAt,
      title: item.title,
      keterangan: item.keterangan,
      employeeId: item.employeeId,
      nik: item.nik.isEmpty ? nik : item.nik,
      department: item.department,
      position: item.position,
      replacementName: item.replacementName,
      days: item.days,
      phone: item.phone.isNotEmpty
          ? item.phone
          : (karyawan['phone'] ?? '').toString().trim(),
      targetLeaderName: item.targetLeaderName,
      approvedByName: item.approvedByName,
      catatanLeader: item.catatanLeader,
      leaderUserId: item.leaderUserId,
      approvedByUserId: item.approvedByUserId,
    );
  }

  void _geserBulanRingkasan(int delta) {
    if (!mounted || _isLoading || _isLoadingIzin) return;
    final DateTime target = DateTime(
      _tahunRingkasan,
      _bulanRingkasan + delta,
      1,
    );
    setState(() {
      _bulanRingkasan = target.month;
      _tahunRingkasan = target.year;
    });
    _fetchPengajuan();
    _fetchIzinKeluar();
  }

  List<_PengajuanCuti> _cutiDalamPeriode() =>
      _visiblePengajuan().where(_sesuaiPeriode).toList();

  int _cutiStatusCount(String statusKey) {
    final List<_PengajuanCuti> items = _cutiDalamPeriode();
    if (statusKey == 'all') return items.length;
    final int kode = statusKey == 'pending'
        ? 1
        : statusKey == 'approved'
            ? 2
            : 3;
    return items
        .where((_PengajuanCuti item) => _statusCode(item.status) == kode)
        .length;
  }

  Future<void> _fetchIzinKeluar() async {
    if (!mounted) return;
    setState(() {
      _isLoadingIzin = true;
      _izinError = null;
    });
    try {
      final List<IzinKeluarItem> items = await IzinKeluarService.fetch(
        allScope: _isHr || _isLeaveLeader,
        scope: _scope,
        bulan: _bulanRingkasan,
        tahun: _tahunRingkasan,
        client: _client,
      );
      if (!mounted) return;
      setState(() {
        _izinItems = items;
        _isLoadingIzin = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _izinItems = const <IzinKeluarItem>[];
        _izinError = 'Gagal terhubung ke server';
        _isLoadingIzin = false;
      });
    }
  }

  Future<void> _decideIzin(IzinKeluarItem item, String status) async {
    if (_processingIzinIds.contains(item.id)) return;
    final bool setuju = status == 'approved';
    final TextEditingController catatanController = TextEditingController();
    final bool? yakin = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: Text(setuju ? 'Setujui izin keluar?' : 'Tolak izin keluar?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Catatan untuk ${item.namaKaryawan}${setuju ? '' : ' (alasan penolakan)'}',
              style: const TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: catatanController,
              maxLines: 3,
              decoration: const InputDecoration(
                hintText: 'Tulis catatan (opsional)',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(setuju ? 'Setujui' : 'Tolak'),
          ),
        ],
      ),
    );
    if (yakin != true || !mounted) return;

    setState(() => _processingIzinIds.add(item.id));
    try {
      await IzinKeluarService.decide(
        item.id,
        status,
        catatanHr: catatanController.text.trim(),
        client: _client,
      );
      if (!mounted) return;
      _showMessage(
        status == 'approved' ? 'Izin keluar disetujui.' : 'Izin keluar ditolak.',
      );
      await _fetchIzinKeluar();
    } on IzinKeluarException catch (e) {
      if (mounted) _showMessage(e.message);
    } finally {
      catatanController.dispose();
      if (mounted) setState(() => _processingIzinIds.remove(item.id));
    }
  }

  bool _sesuaiPeriodeIzin(IzinKeluarItem item) {
    final DateTime? tanggal =
        _parseDateValue(item.createdAt) ?? _parseDateValue(item.tanggal);
    if (tanggal == null) return true;
    return tanggal.year == _tahunRingkasan && tanggal.month == _bulanRingkasan;
  }

  bool _sesuaiFilterIzin(IzinKeluarItem item) {
    if (!_sesuaiPeriodeIzin(item)) return false;
    if (_filterStatus == 'all') return true;
    final int? kode = _statusCode(item.status);
    switch (_filterStatus) {
      case 'pending':
        return kode == 1;
      case 'approved':
        return kode == 2;
      case 'rejected':
        return kode == 3;
      default:
        return true;
    }
  }

  List<IzinKeluarItem> _izinDalamPeriode() =>
      _visibleIzin().where(_sesuaiPeriodeIzin).toList();

  int _izinStatusCount(String statusKey) {
    final List<IzinKeluarItem> items = _izinDalamPeriode();
    if (statusKey == 'all') return items.length;
    final int kode = statusKey == 'pending'
        ? 1
        : statusKey == 'approved'
            ? 2
            : 3;
    return items.where((IzinKeluarItem item) => _statusCode(item.status) == kode).length;
  }

  String _namaLeaderIzin(IzinKeluarItem item) {
    if (item.targetLeaderName.isNotEmpty) return item.targetLeaderName;
    if (item.leaderUserId == 0) return '';
    for (final LeaveLeader leader in _leaders) {
      if (leader.userId == item.leaderUserId) return leader.displayName;
    }
    return '';
  }

  Widget _buildRingkasanIzinCard() {
    final String namaBulan = DateFormat('MMMM', 'id_ID')
        .format(DateTime(_tahunRingkasan, _bulanRingkasan));
    final bool sibuk = _isLoading || _isLoadingIzin;
    return _buildRingkasanCardShell(
      namaBulan: namaBulan,
      subtitle: 'Statistik pengajuan izin keluar karyawan',
      isRefreshing: _isLoadingIzin,
      onRefresh: _fetchIzinKeluar,
      error: _izinError,
      sibuk: sibuk,
      total: _izinStatusCount('all'),
      menunggu: _izinStatusCount('pending'),
      disetujui: _izinStatusCount('approved'),
      ditolak: _izinStatusCount('rejected'),
    );
  }

  Widget _buildIzinKeluarCard() {
    if (_isLoadingIzin) {
      return const SectionCard(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 32),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }

    if (_izinError != null) {
      return SectionCard(
        child: Column(
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              size: 32,
              color: AppColors.textSecondary,
            ),
            const SizedBox(height: 10),
            Text(
              _izinError!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 12),
            TextButton.icon(
              onPressed: _fetchIzinKeluar,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Coba lagi'),
            ),
          ],
        ),
      );
    }

    final List<IzinKeluarItem> tersaring =
        _visibleIzin().where(_sesuaiFilterIzin).toList();

    if (tersaring.isEmpty) {
      return SectionCard(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 28),
          child: Center(
            child: Text(
              _izinItems.isEmpty
                  ? 'Belum ada pengajuan izin keluar'
                  : 'Tidak ada pengajuan untuk filter ini',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ),
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: tersaring.length,
      itemBuilder: (BuildContext context, int index) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: _buildIzinItem(tersaring[index]),
        );
      },
    );
  }

  Future<void> _tampilkanDetailIzin(IzinKeluarItem item) async {
    final String namaLeader = _namaLeaderIzin(item);
    final bool isPending = _statusCode(item.status) == 1;
    final bool bisaApprove = CutiApprovalAccess.canApprove(
      isHr: _isHr,
      isLeaveLeader: _isLeaveLeader,
      isPending: isPending,
      leaderUserId: item.leaderUserId,
      currentUserId: AppSession.getUserId(),
    );
    final List<RiwayatDetailItem> detailItems = <RiwayatDetailItem>[
      RiwayatDetailItem(label: 'Nama Karyawan', value: item.namaKaryawan),
      RiwayatDetailItem(label: 'Status', value: _statusLabel(item.status)),
      RiwayatDetailItem(label: 'Kategori', value: item.kategori),
      RiwayatDetailItem(label: 'Alasan', value: item.alasan),
      RiwayatDetailItem(label: 'Tanggal', value: _formatDate(item.tanggal)),
      RiwayatDetailItem(label: 'Jam Keluar', value: item.jamKeluarPendek),
      RiwayatDetailItem(label: 'Jam Kembali', value: item.jamKembaliPendek),
      if (namaLeader.isNotEmpty)
        RiwayatDetailItem(label: 'Ditujukan ke', value: namaLeader),
      if (item.approvedByName.isNotEmpty)
        RiwayatDetailItem(label: 'Diproses oleh', value: item.approvedByName),
      if (item.catatanHr.isNotEmpty)
        RiwayatDetailItem(label: 'Catatan', value: item.catatanHr),
    ];
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext detailContext) => RiwayatDetailScreen(
          title: item.kategori.isEmpty
              ? 'Detail Pengajuan Izin Keluar'
              : item.kategori,
          category: 'Izin Keluar',
          dateLabel: _formatDate(item.tanggal),
          items: detailItems,
          author: item.namaKaryawan,
          authorIcon: Icons.person_outline_rounded,
          statusLabel: _statusLabel(item.status),
          statusColor: _statusColor(item.status),
          showStatusBadge: false,
          processStatus: _statusLabel(item.status),
          processReason: item.catatanHr,
          processApproverName: item.approvedByName,
          processLeaderName: namaLeader,
          processSubmissionTime: _formatDate(item.tanggal),
          pipelineStyle: true,
          processStep1Title: 'Diajukan',
          processStep2Title: 'Menunggu',
          processPendingSubtitle: 'Menunggu persetujuan',
          processReplyTitle: 'CATATAN HR',
          processReplyActor: 'HR',
          actions: bisaApprove
              ? <Widget>[
                  FilledButton.icon(
                    onPressed: () async {
                      Navigator.of(detailContext).pop();
                      await Future<void>.delayed(
                        const Duration(milliseconds: 250),
                      );
                      if (!mounted) return;
                      await _decideIzin(item, 'approved');
                    },
                    icon: const Icon(Icons.check_circle_outline, size: 18),
                    label: const Text('Setujui'),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.success,
                      foregroundColor: Colors.white,
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      Navigator.of(detailContext).pop();
                      await Future<void>.delayed(
                        const Duration(milliseconds: 250),
                      );
                      if (!mounted) return;
                      await _decideIzin(item, 'rejected');
                    },
                    icon: const Icon(Icons.cancel_outlined, size: 18),
                    label: const Text('Tolak'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.danger,
                      side: const BorderSide(color: AppColors.danger),
                    ),
                  ),
                ]
              : const <Widget>[],
        ),
      ),
    );
  }

  Widget _buildIzinItem(IzinKeluarItem item) {
    final String statusLabel = _statusLabel(item.status);
    final Color statusColor = _statusColor(item.status);
    final bool isPending = _statusCode(item.status) == 1;
    final bool isProcessing = _processingIzinIds.contains(item.id);
    final bool bisaApprove = CutiApprovalAccess.canApprove(
      isHr: _isHr,
      isLeaveLeader: _isLeaveLeader,
      isPending: isPending,
      leaderUserId: item.leaderUserId,
      currentUserId: AppSession.getUserId(),
    );
    final String namaLeader = _namaLeaderIzin(item);

    return SectionCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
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
                child: Text(
                  item.namaKaryawan,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              StatusBadge(label: statusLabel, color: statusColor),
            ],
          ),
                    const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.notes_rounded, size: 15, color: AppColors.textSecondary),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        item.alasan,
                        style: const TextStyle(fontSize: 12.5, height: 1.35, color: AppColors.textPrimary),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(Icons.date_range_rounded, size: 15, color: AppColors.textSecondary),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${_formatDate(item.tanggal)} • ${item.jamKeluarPendek} - ${item.jamKembaliPendek}',
                        style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(Icons.label_outline_rounded, size: 15, color: AppColors.textSecondary),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(item.kategori, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => _tampilkanDetailIzin(item),
              icon: const Icon(Icons.visibility_outlined, size: 16),
              label: const Text('Lihat Detail'),
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: const Size(0, 28),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
          ),
          if (item.catatanHr.isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.chat_bubble_outline_rounded,
                  size: 15,
                  color: AppColors.textSecondary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Catatan: ${item.catatanHr}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (namaLeader.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Ditujukan ke: $namaLeader',
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
          ],
          if (statusLabel == 'Disetujui' && item.approvedByName.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Disetujui oleh ${item.approvedByName}',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.success,
              ),
            ),
          ],
          if (statusLabel == 'Ditolak' && item.approvedByName.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Ditolak oleh ${item.approvedByName}',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.danger,
              ),
            ),
          ],
          if (bisaApprove) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: isPending && !isProcessing
                        ? () => _decideIzin(item, 'approved')
                        : null,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.success,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(42),
                    ),
                    icon: isProcessing
                        ? const SizedBox(
                            width: 15,
                            height: 15,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.check_rounded, size: 18),
                    label: const Text('Setujui'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: isPending && !isProcessing
                        ? () => _decideIzin(item, 'rejected')
                        : null,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.danger,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(42),
                    ),
                    icon: const Icon(Icons.close_rounded, size: 18),
                    label: const Text('Tolak'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  int get _cutiPendingCount => _visiblePengajuan()
      .where((_PengajuanCuti item) => _statusCode(item.status) == 1)
      .length;

  int get _izinPendingCount => _visibleIzin()
      .where((IzinKeluarItem item) => _statusCode(item.status) == 1)
      .length;

  Widget _buildCategorySelector() {
    return Row(
      children: <Widget>[
        Expanded(child: _buildCategoryButton(0, 'Persetujuan Cuti', _cutiPendingCount)),
        const SizedBox(width: 10),
        Expanded(
          child: _buildCategoryButton(
            1,
            'Persetujuan Izin Keluar',
            _izinPendingCount,
          ),
        ),
      ],
    );
  }

  Widget _buildCategoryButton(int value, String label, int pending) {
    final bool aktif = _kategori == value;
    final Widget child = Text('$label ($pending)');
    return SizedBox(
      width: double.infinity,
      child: aktif
          ? FilledButton.icon(
              onPressed: () => setState(() => _kategori = value),
              icon: const Icon(Icons.check_circle_outline_rounded, size: 17),
              label: child,
            )
          : OutlinedButton.icon(
              onPressed: () => setState(() => _kategori = value),
              icon: const Icon(Icons.radio_button_unchecked_rounded, size: 17),
              label: child,
            ),
    );
  }

  Widget _buildLeaderCard() {
    return SectionCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Daftar SLT Pemberi Persetujuan Cuti',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Senior Leadership Team',
                      style: TextStyle(
                        fontSize: 10.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (_isHr)
                TextButton.icon(
                  onPressed: _tambahLeaderDialog,
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Tambah SLT'),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (_isLoadingLeaders)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 18),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_leaders.isEmpty)
            const Text(
              'Belum ada SLT terdaftar.',
              style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                horizontalMargin: 0,
                columnSpacing: 12,
                headingRowColor:
                    WidgetStateProperty.all<Color>(AppColors.field),
                columns: <DataColumn>[
                  const DataColumn(
                    label: Text('No'),
                    columnWidth: FixedColumnWidth(44),
                  ),
                  const DataColumn(
                    label: Text('Nama SLT'),
                    columnWidth: FixedColumnWidth(170),
                  ),
                  const DataColumn(
                    label: Text('Jabatan'),
                    columnWidth: FixedColumnWidth(170),
                  ),
                  if (_isHr)
                    const DataColumn(
                      label: Text('Aksi'),
                      columnWidth: FixedColumnWidth(92),
                    ),
                ],
                rows: _leaders.asMap().entries.map((MapEntry<int, LeaveLeader> entry) {
                  final int index = entry.key;
                  final LeaveLeader leader = entry.value;
                  return DataRow(
                    cells: <DataCell>[
                      DataCell(
                        Text(
                          '${index + 1}',
                          style: const TextStyle(fontSize: 11.5),
                        ),
                      ),
                      DataCell(
                        Text(
                          leader.nama,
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
                          leader.jabatan.isEmpty ? '-' : leader.jabatan,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11.5),
                        ),
                      ),
                      if (_isHr)
                        DataCell(
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                tooltip: 'Edit SLT',
                                icon: const Icon(
                                  Icons.edit_outlined,
                                  size: 18,
                                  color: AppColors.primary,
                                ),
                                onPressed: () => _editLeaderDialog(leader),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                tooltip: 'Hapus SLT',
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  size: 18,
                                  color: AppColors.danger,
                                ),
                                onPressed: () => _hapusLeader(leader),
                              ),
                            ],
                          ),
                        ),
                    ],
                  );
                }).toList(),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _tambahLeaderDialog() async {
    final _TambahLeaderResult? hasil = await showDialog<_TambahLeaderResult>(
      context: context,
      builder: (BuildContext dialogContext) =>
          _TambahLeaderDialog(users: _eligibleUsers, client: _client),
    );
    if (hasil == null || !mounted) return;
    try {
      await LeaveLeaderService.add(
        hasil.userId,
        jabatan: hasil.jabatan,
        client: _client,
      );
      if (!mounted) return;
      _showMessage('SLT berhasil ditambahkan');
      await _fetchLeaders();
    } on LeaveLeaderException catch (e) {
      if (mounted) _showMessage(e.message);
    }
  }

  Future<void> _editLeaderDialog(LeaveLeader leader) async {
    final String? jabatan = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) =>
          _EditLeaderDialog(leader: leader, client: _client),
    );
    if (jabatan == null || !mounted) return;
    try {
      await EmployeeRequest.updateSltApprover(
        id: leader.id,
        userId: leader.userId,
        employeeId: leader.employeeId,
        jabatan: jabatan,
        client: _client,
      );
      LeaveLeaderService.notifyChanged();
      if (!mounted) return;
      _showMessage('Data SLT berhasil diperbarui');
      await _fetchLeaders();
    } catch (e) {
      if (mounted) _showMessage(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> _hapusLeader(LeaveLeader leader) async {
    final bool? yakin = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text('Hapus SLT?'),
        content: Text('${leader.displayName} akan dihapus dari daftar SLT.'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (yakin != true || !mounted) return;
    try {
      await LeaveLeaderService.remove(leader.id, client: _client);
      if (!mounted) return;
      _showMessage('SLT berhasil dihapus');
      await _fetchLeaders();
    } on LeaveLeaderException catch (e) {
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (BuildContext dialogContext) => AlertDialog(
          title: const Text('Gagal menghapus SLT'),
          content: Text(e.message),
          actions: <Widget>[
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Tutup'),
            ),
          ],
        ),
      );
    }
  }

  Widget _buildRingkasanCard() {
    final String namaBulan = DateFormat('MMMM', 'id_ID')
        .format(DateTime(_tahunRingkasan, _bulanRingkasan));
    final bool sibuk = _isLoading || _isLoadingIzin;
    return _buildRingkasanCardShell(
      namaBulan: namaBulan,
      subtitle: 'Statistik pengajuan cuti karyawan',
      isRefreshing: _isLoading,
      onRefresh: _fetchPengajuan,
      error: _error,
      sibuk: sibuk,
      total: _cutiStatusCount('all'),
      menunggu: _cutiStatusCount('pending'),
      disetujui: _cutiStatusCount('approved'),
      ditolak: _cutiStatusCount('rejected'),
    );
  }

  Widget _buildRingkasanCardShell({
    required String namaBulan,
    required String subtitle,
    required bool isRefreshing,
    required VoidCallback onRefresh,
    required String? error,
    required bool sibuk,
    required int total,
    required int menunggu,
    required int disetujui,
    required int ditolak,
  }) {
    return SectionCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 10, 14),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: <Color>[
                  AppColors.primary.withValues(alpha: 0.10),
                  AppColors.primary.withValues(alpha: 0.03),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.primary.withValues(alpha: 0.14)),
                  ),
                  child: const Icon(Icons.insights_rounded, size: 20, color: AppColors.primary),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Ringkasan Bulan $namaBulan $_tahunRingkasan',
                        style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                      ),
                      const SizedBox(height: 2),
                      Text(subtitle, style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
                    ],
                  ),
                ),
                SizedBox(
                  width: 36,
                  height: 36,
                  child: isRefreshing
                      ? const Padding(
                          padding: EdgeInsets.all(9),
                          child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
                        )
                      : IconButton(
                          onPressed: onRefresh,
                          tooltip: 'Muat ulang ringkasan',
                          color: AppColors.primary,
                          icon: const Icon(Icons.refresh_rounded, size: 20),
                        ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (error != null) ...[
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: AppColors.danger.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(error, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                  ),
                ],
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton(
                        onPressed: sibuk ? null : () => _geserBulanRingkasan(-1),
                        tooltip: 'Bulan sebelumnya',
                        icon: const Icon(Icons.chevron_left_rounded, size: 20),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(999)),
                        child: Text(
                          '$_bulanRingkasan/$_tahunRingkasan',
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                        ),
                      ),
                      IconButton(
                        onPressed: sibuk ? null : () => _geserBulanRingkasan(1),
                        tooltip: 'Bulan berikutnya',
                        icon: const Icon(Icons.chevron_right_rounded, size: 20),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    _buildRingkasanStat(label: 'Total', value: total, color: AppColors.primary, icon: Icons.format_list_bulleted_rounded, filterKey: 'all'),
                    const SizedBox(width: 8),
                    _buildRingkasanStat(label: 'Menunggu', value: menunggu, color: AppColors.pending, icon: Icons.schedule_rounded, filterKey: 'pending'),
                    const SizedBox(width: 8),
                    _buildRingkasanStat(label: 'Disetujui', value: disetujui, color: AppColors.success, icon: Icons.check_circle_outline_rounded, filterKey: 'approved'),
                    const SizedBox(width: 8),
                    _buildRingkasanStat(label: 'Ditolak', value: ditolak, color: AppColors.danger, icon: Icons.cancel_outlined, filterKey: 'rejected'),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRingkasanStat({
    required String label,
    required int value,
    required Color color,
    required IconData icon,
    required String filterKey,
  }) {
    final bool aktif = _filterStatus == filterKey;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _filterStatus = filterKey),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
          decoration: BoxDecoration(
            color: aktif
                ? color.withValues(alpha: 0.18)
                : color.withValues(alpha: 0.09),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: aktif ? color : Colors.transparent,
              width: 2,
            ),
          ),
          child: Column(
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(height: 5),
              Text(
                '$value',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 10,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  bool _sesuaiPeriode(_PengajuanCuti item) {
    final DateTime? tanggal = _parseDateValue(item.createdAt) ??
        _parseDateValue(item.leaveFrom);
    if (tanggal == null) return true;
    return tanggal.year == _tahunRingkasan && tanggal.month == _bulanRingkasan;
  }

  bool _sesuaiFilter(_PengajuanCuti item) {
    if (!_sesuaiPeriode(item)) return false;
    if (_filterStatus == 'all') return true;
    final int? kode = _statusCode(item.status);
    switch (_filterStatus) {
      case 'pending':
        return kode == 1;
      case 'approved':
        return kode == 2;
      case 'rejected':
        return kode == 3;
      default:
        return true;
    }
  }

  Future<void> _konfirmasiStatus(_PengajuanCuti item, int status) async {
    final bool setuju = status == 2;
    final TextEditingController commentController = TextEditingController();
    final bool? yakin = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text(setuju ? 'Setujui cuti?' : 'Tolak cuti?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Komentar untuk ${item.employeeName}${setuju ? '' : ' (alasan penolakan)'}',
              style: const TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: commentController,
              maxLines: 3,
              decoration: const InputDecoration(
                hintText: 'Tulis komentar (opsional)',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(setuju ? 'Setujui' : 'Tolak'),
          ),
        ],
      ),
    );
    if (yakin != true) return;
    await _updateStatus(item, status, commentController.text.trim());
  }

  Future<void> _updateStatus(
    _PengajuanCuti target,
    int status,
    String comment,
  ) async {
    if (_processingIds.contains(target.id)) return;

    setState(() => _processingIds.add(target.id));

    try {
      final String? token = await AppSession.resolveToken();

      final http.Response response = await _client
          .post(
            Uri.parse(_approveUrl),
            headers: ApiConfig.authHeaders(token),
            body: jsonEncode(<String, dynamic>{
              'leave_id': target.id,
              'status': status,
              'comment': comment,
            }),
          )
          .timeout(const Duration(seconds: 20));

      if (!mounted) return;

      if (response.statusCode == 200) {
        setState(() {
          _pengajuan = _pengajuan
              .map(
                (item) => item.id == target.id
                    ? _PengajuanCuti(
                        id: item.id,
                        employeeName: item.employeeName,
                        reason: item.reason,
                        leaveFrom: item.leaveFrom,
                        leaveTo: item.leaveTo,
                        status: status.toString(),
                        comment: comment.isEmpty ? item.comment : comment,
                        createdAt: item.createdAt,
                        title: item.title,
                        keterangan: item.keterangan,
                        employeeId: item.employeeId,
                        nik: item.nik,
                        department: item.department,
                        position: item.position,
                        replacementName: item.replacementName,
                        days: item.days,
                        targetLeaderName: item.targetLeaderName,
                        approvedByName: item.approvedByName,
                        catatanLeader: item.catatanLeader,
                        leaderUserId: item.leaderUserId,
                        approvedByUserId: item.approvedByUserId,
                      )
                    : item,
              )
              .toList();
        });
        CutiRefresh.notify(
          update: LeaveUpdate(
            status: status,
            title: target.title.isEmpty ? target.reason : target.title,
          ),
        );
        LeaveBalanceService.refresh();
        _showMessage('Status berhasil diubah');
        await _fetchPengajuan();
      } else {
        _showMessage(
          _apiErrorMessage(
            response,
            'Gagal mengubah status (HTTP ${response.statusCode}).',
          ),
        );
      }
    } catch (_) {
      if (!mounted) return;
      _showMessage('Gagal terhubung ke server');
    } finally {
      if (mounted) {
        setState(() => _processingIds.remove(target.id));
      }
    }
  }

  String _apiErrorMessage(http.Response response, String fallback) {
    final String body = response.body.trim();
    if (body.isEmpty) return fallback;

    try {
      final dynamic decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        final dynamic message =
            decoded['message'] ?? decoded['error'] ?? decoded['pesan'];
        if (message is String && message.trim().isNotEmpty) {
          return message.trim();
        }
      }
    } on FormatException {
      return body.length <= 140 ? body : fallback;
    }

    return body.length <= 140 ? body : fallback;
  }

  void _showMessage(String message) {
    AppToast.show(message, type: AppToast.typeFromMessage(message));
  }

  static String _formatJamSingkat(String value) {
    final List<String> parts = value.trim().split(':');
    if (parts.length < 2) return value.trim();
    return '${parts[0].padLeft(2, '0')}:${parts[1].padLeft(2, '0')}';
  }

  String _formatDate(String value) {
    final String trimmed = value.trim();
    if (trimmed.isEmpty || trimmed == '-') return '-';

    final DateTime? parsed = _parseDateValue(trimmed);
    if (parsed == null) return trimmed;

    return DateFormat('d MMMM yyyy', 'id_ID').format(parsed);
  }

  DateTime? _parseDateValue(String value) {
    final DateTime? parsed = DateTime.tryParse(value);
    if (parsed != null) return parsed;

    for (final String format in <String>[
      'dd/MM/yyyy',
      'd/M/yyyy',
      'dd/MM/yy',
      'd/M/yy',
      'dd-MM-yyyy',
    ]) {
      try {
        final DateTime? formatted = DateFormat(format).tryParse(value);
        if (formatted != null) return formatted;
      } on FormatException {
        continue;
      }
    }

    final int? timestamp = int.tryParse(value);
    if (timestamp == null) return null;

    final bool inSeconds = timestamp.abs() < 100000000000;
    return DateTime.fromMillisecondsSinceEpoch(
      inSeconds ? timestamp * 1000 : timestamp,
    );
  }

  int? _statusCode(String status) {
    final String normalized = status.trim().toLowerCase();

    if (normalized == '1' ||
        normalized == 'menunggu' ||
        normalized == 'pending') {
      return 1;
    }
    if (normalized == '2' ||
        normalized == 'disetujui' ||
        normalized == 'approved' ||
        normalized == 'approve') {
      return 2;
    }
    if (normalized == '3' ||
        normalized == 'ditolak' ||
        normalized == 'rejected' ||
        normalized == 'reject') {
      return 3;
    }

    return null;
  }

  String _statusLabel(String status) {
    switch (_statusCode(status)) {
      case 2:
        return 'Disetujui';
      case 3:
        return 'Ditolak';
      default:
        return 'Menunggu';
    }
  }

  Color _statusColor(String status) {
    switch (_statusCode(status)) {
      case 2:
        return AppColors.success;
      case 3:
        return AppColors.danger;
      default:
        return AppColors.pending;
    }
  }

  bool get _isHrReadOnlyCutiIzin => _isHr && !_isLeaveLeader;

  @override
  Widget build(BuildContext context) {
    final String title = _isHrReadOnlyCutiIzin ? 'Riwayat Cuti & Izin' : 'Persetujuan';
    return Scaffold(
      appBar: GlassAppBar(title: Text(title)),
      body: SafeArea(
        top: false,
        child: AppRefreshIndicator(
          onRefresh: () async {
            await Future.wait<void>(<Future<void>>[
              _fetchPengajuan(),
              _fetchIzinKeluar(),
            ]);
          },
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _isHrReadOnlyCutiIzin
                      ? 'Lihat seluruh riwayat pengajuan cuti dan izin keluar karyawan.'
                      : 'Tinjau dan proses pengajuan cuti serta izin keluar karyawan.',
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 20),
                _buildLeaderCard(),
                const SizedBox(height: 16),
                _buildCategorySelector(),
                const SizedBox(height: 16),
                if (_kategori == 0) ...<Widget>[
                  _buildRingkasanCard(),
                  const SizedBox(height: 20),
                  Row(
                    children: <Widget>[
                      const Expanded(
                        child: Text(
                          'Daftar Pengajuan Cuti',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      if (!_isLoading && _error == null)
                        Text(
                          '${_visiblePengajuan().length} data',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondary,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _buildList(),
                ] else ...<Widget>[
                  _buildRingkasanIzinCard(),
                  const SizedBox(height: 20),
                  Row(
                    children: <Widget>[
                      const Expanded(
                        child: Text(
                          'Daftar Pengajuan Izin Keluar',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      if (!_isLoadingIzin && _izinError == null)
                        Text(
                          '${_visibleIzin().length} data',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondary,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _buildIzinKeluarCard(),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildList() {
    if (_isLoading) {
      return const SectionCard(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 32),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }

    if (_error != null) {
      return SectionCard(
        child: Column(
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              size: 32,
              color: AppColors.textSecondary,
            ),
            const SizedBox(height: 10),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 12),
            TextButton.icon(
              onPressed: _fetchPengajuan,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Coba lagi'),
            ),
          ],
        ),
      );
    }

    final List<_PengajuanCuti> tersaring =
        _visiblePengajuan().where(_sesuaiFilter).toList();

    if (tersaring.isEmpty) {
      return SectionCard(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 28),
          child: Center(
            child: Text(
              _pengajuan.isEmpty
                  ? 'Belum ada pengajuan cuti'
                  : 'Tidak ada pengajuan untuk filter ini',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ),
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: tersaring.length,
      itemBuilder: (BuildContext context, int index) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: _buildItem(tersaring[index]),
        );
      },
    );
  }

  Future<void> _tampilkanDetail(_PengajuanCuti item) async {
    final String judul = item.title.isNotEmpty
        ? item.title
        : (item.reason == '-' ? 'Detail Pengajuan Cuti' : item.reason);
    final bool isPending = _statusCode(item.status) == 1;
    final bool bisaApprove = CutiApprovalAccess.canApprove(
      isHr: _isHr,
      isLeaveLeader: _isLeaveLeader,
      isPending: isPending,
      leaderUserId: item.leaderUserId,
      currentUserId: AppSession.getUserId(),
    );
    final List<RiwayatDetailItem> detailItems = <RiwayatDetailItem>[
      RiwayatDetailItem(label: 'Nama Karyawan', value: item.employeeName),
      if (item.department.isNotEmpty)
        RiwayatDetailItem(label: 'Departemen', value: item.department),
      if (item.position.isNotEmpty)
        RiwayatDetailItem(label: 'Jabatan', value: item.position),
      RiwayatDetailItem(label: 'Status', value: _statusLabel(item.status)),
      if (item.title.isNotEmpty)
        RiwayatDetailItem(label: 'Judul Cuti', value: item.title),
      RiwayatDetailItem(label: 'Alasan', value: _detailKeterangan(item)),
      RiwayatDetailItem(
        label: 'Tanggal Mulai',
        value: _formatDate(item.leaveFrom),
      ),
      RiwayatDetailItem(
        label: 'Tanggal Selesai',
        value: _formatDate(item.leaveTo),
      ),
      if (item.days > 0)
        RiwayatDetailItem(label: 'Jumlah Hari', value: '${item.days} hari'),
      if (item.replacementName.isNotEmpty)
        RiwayatDetailItem(label: 'Pengganti', value: item.replacementName),
      if (item.targetLeaderName.isNotEmpty)
        RiwayatDetailItem(label: 'Ditujukan ke', value: item.targetLeaderName),
      if (item.createdAt.isNotEmpty)
        RiwayatDetailItem(label: 'Diajukan', value: _formatDate(item.createdAt)),
      if (item.comment.isNotEmpty)
        RiwayatDetailItem(label: 'Komentar HR', value: item.comment),
    ];
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext detailContext) => RiwayatDetailScreen(
          title: judul,
          category: 'Pengajuan Cuti',
          dateLabel: item.createdAt.isNotEmpty
              ? _formatDate(item.createdAt)
              : _formatDate(item.leaveFrom),
          items: detailItems,
          author: item.employeeName,
          authorIcon: Icons.person_outline_rounded,
          statusLabel: _statusLabel(item.status),
          statusColor: _statusColor(item.status),
          showStatusBadge: false,
          processStatus: _statusLabel(item.status),
          processReason: item.comment.isNotEmpty
              ? item.comment
              : item.catatanLeader,
          processApproverName: item.approvedByName,
          processLeaderName: item.targetLeaderName,
          processSubmissionTime: item.createdAt.isNotEmpty
              ? _formatDate(item.createdAt)
              : _formatDate(item.leaveFrom),
          pipelineStyle: true,
          processStep1Title: 'Diajukan',
          processStep2Title: 'Menunggu',
          processPendingSubtitle: 'Menunggu persetujuan',
          processReplyTitle: 'CATATAN HR',
          processReplyActor: 'HR',
          actions: bisaApprove
              ? <Widget>[
                  FilledButton.icon(
                    onPressed: () async {
                      Navigator.of(detailContext).pop();
                      await Future<void>.delayed(
                        const Duration(milliseconds: 250),
                      );
                      if (!mounted) return;
                      await _konfirmasiStatus(item, 2);
                    },
                    icon: const Icon(Icons.check_circle_outline, size: 18),
                    label: const Text('Setujui'),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.success,
                      foregroundColor: Colors.white,
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      Navigator.of(detailContext).pop();
                      await Future<void>.delayed(
                        const Duration(milliseconds: 250),
                      );
                      if (!mounted) return;
                      await _konfirmasiStatus(item, 3);
                    },
                    icon: const Icon(Icons.cancel_outlined, size: 18),
                    label: const Text('Tolak'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.danger,
                      side: const BorderSide(color: AppColors.danger),
                    ),
                  ),
                ]
              : const <Widget>[],
        ),
      ),
    );
  }

  String _detailKeterangan(_PengajuanCuti item) {
    if (item.keterangan.isNotEmpty && item.keterangan != item.reason) {
      return item.keterangan;
    }
    if (item.reason.isEmpty || item.reason == '-') return '-';
    if (item.title.isNotEmpty && item.reason.startsWith(item.title)) {
      final String sisa = item.reason.substring(item.title.length).trim();
      if (sisa.startsWith('-')) return sisa.substring(1).trim();
      if (sisa.isNotEmpty) return sisa;
    }
    return item.reason;
  }

  Widget _buildItem(_PengajuanCuti item) {
    final String statusLabel = _statusLabel(item.status);
    final Color statusColor = _statusColor(item.status);
    final bool isPending = _statusCode(item.status) == 1;
    final bool isProcessing = _processingIds.contains(item.id);
    final bool bisaApprove = CutiApprovalAccess.canApprove(
      isHr: _isHr,
      isLeaveLeader: _isLeaveLeader,
      isPending: isPending,
      leaderUserId: item.leaderUserId,
      currentUserId: AppSession.getUserId(),
    );

    return SectionCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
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
                child: Text(
                  item.employeeName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              StatusBadge(label: statusLabel, color: statusColor),
            ],
          ),
          if (item.category.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            StatusBadge(
              label: 'Kategori: ${item.category}',
              color: AppColors.primary,
              icon: Icons.category_outlined,
            ),
          ],
          if (CutiKategori.isSetengahHari(item.category) &&
              item.startTime.isNotEmpty &&
              item.endTime.isNotEmpty) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              'Jam: ${_formatJamSingkat(item.startTime)} - ${_formatJamSingkat(item.endTime)}',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.primary),
            ),
          ],
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.notes_rounded, size: 15, color: AppColors.textSecondary),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        item.reason,
                        style: const TextStyle(fontSize: 12.5, height: 1.35, color: AppColors.textPrimary),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(Icons.date_range_rounded, size: 15, color: AppColors.textSecondary),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${_formatDate(item.leaveFrom)} - ${_formatDate(item.leaveTo)}',
                        style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => _tampilkanDetail(item),
              icon: const Icon(Icons.visibility_outlined, size: 16),
              label: const Text('Lihat Detail'),
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: const Size(0, 28),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
          ),
          if (item.comment.isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.chat_bubble_outline_rounded,
                  size: 15,
                  color: AppColors.textSecondary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Komentar HR: ${item.comment}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (item.targetLeaderName.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Ditujukan ke: ${item.targetLeaderName}',
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
          ],
          if (statusLabel == 'Disetujui' && item.approvedByName.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Disetujui oleh ${item.approvedByName}',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.success,
              ),
            ),
          ],
          if (statusLabel == 'Ditolak' && item.approvedByName.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Ditolak oleh ${item.approvedByName}',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.danger,
              ),
            ),
            if (item.catatanLeader.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                'Catatan SLT: ${item.catatanLeader}',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ],
          if (bisaApprove) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: isPending && !isProcessing
                        ? () => _konfirmasiStatus(item, 2)
                        : null,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.success,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(42),
                  ),
                  icon: isProcessing
                      ? const SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.check_rounded, size: 18),
                  label: const Text('Setujui'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: isPending && !isProcessing
                      ? () => _konfirmasiStatus(item, 3)
                      : null,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.danger,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(42),
                  ),
                  icon: const Icon(Icons.close_rounded, size: 18),
                  label: const Text('Tolak'),
                ),
              ),
            ],
          ),
          ],
        ],
      ),
    );
  }
}

class _PengajuanCuti {
  const _PengajuanCuti({
    required this.id,
    required this.employeeName,
    required this.reason,
    required this.leaveFrom,
    required this.leaveTo,
    required this.status,
    this.comment = '',
    this.createdAt = '',
    this.title = '',
    this.keterangan = '',
    this.employeeId = 0,
    this.nik = '',
    this.department = '',
    this.position = '',
    this.replacementName = '',
    this.days = 0,
    this.targetLeaderName = '',
    this.approvedByName = '',
    this.catatanLeader = '',
    this.leaderUserId = 0,
    this.approvedByUserId = 0,
    this.phone = '',
    this.category = '',
    this.startTime = '',
    this.endTime = '',
  });

  factory _PengajuanCuti.fromJson(Map<String, dynamic> json) {
    final String firstName = _stringValue(
      json['first_name'] ?? json['firstName'],
      '',
    );
    final String lastName = _stringValue(
      json['last_name'] ?? json['lastName'],
      '',
    );
    final String fullName = '$firstName $lastName'.trim();

    return _PengajuanCuti(
      id: _intValue(json['id'] ?? json['leave_id']),
      employeeName: _stringValue(
        json['employee_name'] ?? json['name'],
        fullName.isEmpty ? 'Karyawan' : fullName,
      ),
      reason: _stringValue(
        json['reason'] ?? json['type'] ?? json['keterangan'],
        '-',
      ),
      leaveFrom: _stringValue(
        json['leave_from'] ?? json['leav_from'] ?? json['start_date'],
        '-',
      ),
      leaveTo: _stringValue(
        json['leave_to'] ?? json['leav_to'] ?? json['end_date'],
        '-',
      ),
      status: _stringValue(json['status'] ?? json['staus'], '-'),
      comment: _stringValue(json['comment'] ?? json['komentar'], ''),
      createdAt: _stringValue(
        json['created_at'] ?? json['tanggal_pengajuan'],
        '',
      ),
      title: _stringValue(
        json['title'] ?? json['judul'] ?? json['jenis_cuti'],
        '',
      ),
      keterangan: _stringValue(
        json['alasan'] ?? json['keterangan'] ?? json['reason'],
        '',
      ),
      employeeId: _intValue(
        json['employee_id'] ?? json['id_employee'],
      ),
      nik: _stringValue(json['nik'] ?? json['employee_nik'], ''),
      department: _stringValue(
        json['department'] ?? json['departemen'] ?? json['divisi'],
        '',
      ),
      position: _stringValue(
        json['position'] ?? json['jabatan'] ?? json['posisi'],
        '',
      ),
      replacementName: _stringValue(
        json['replacement_name'] ??
            json['pengganti'] ??
            json['replacement_employee_name'],
        '',
      ),
      days: _intValue(json['days'] ?? json['jumlah_hari'] ?? json['total_hari']),
      targetLeaderName: _stringValue(json['target_leader_name'], ''),
      approvedByName: _stringValue(json['approved_by_name'], ''),
      catatanLeader: _stringValue(json['catatan_leader'], ''),
      leaderUserId: _intValue(json['leader_user_id']),
      approvedByUserId: _intValue(json['approved_by_user_id']),
      phone: _stringValue(
        json['mobile_no'] ?? json['no_hp'] ?? json['phone'] ?? json['whatsapp'],
        '',
      ),
      category: _stringValue(
        json['category'] ??
            json['kategori'] ??
            json['jenis_cuti'] ??
            json['leave_category'],
        '',
      ),
      startTime: _stringValue(
        json['start_time'] ?? json['jam_mulai'] ?? json['time_from'],
        '',
      ),
      endTime: _stringValue(
        json['end_time'] ?? json['jam_selesai'] ?? json['time_to'],
        '',
      ),
    );
  }

  final int id;
  final String employeeName;
  final String reason;
  final String leaveFrom;
  final String leaveTo;
  final String status;
  final String comment;
  final String createdAt;
  final String title;
  final String keterangan;
  final int employeeId;
  final String nik;
  final String department;
  final String position;
  final String replacementName;
  final int days;
  final String targetLeaderName;
  final String approvedByName;
  final String catatanLeader;
  final int leaderUserId;
  final int approvedByUserId;
  final String phone;
  final String category;
  final String startTime;
  final String endTime;

  static String _stringValue(dynamic value, String fallback) {
    if (value == null) return fallback;
    final String text = value.toString().trim();
    return text.isEmpty ? fallback : text;
  }

  static int _intValue(dynamic value) {
    if (value is int) return value;
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }
}

class _TambahLeaderResult {
  const _TambahLeaderResult(this.userId, this.jabatan);

  final int userId;
  final String jabatan;
}

class _TambahLeaderDialog extends StatefulWidget {
  const _TambahLeaderDialog({required this.users, this.client});

  final List<EligibleLeaveUser> users;
  final http.Client? client;

  @override
  State<_TambahLeaderDialog> createState() => _TambahLeaderDialogState();
}

class _TambahLeaderDialogState extends State<_TambahLeaderDialog> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _searchController = TextEditingController();
  List<KaryawanItem> _employees = const <KaryawanItem>[];
  List<KaryawanOption> _jabatanOptions = const <KaryawanOption>[];
  int? _selectedUserId;
  String? _selectedJabatan;
  bool _loading = true;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final List<Object> results = await Future.wait<Object>(<Future<Object>>[
        KaryawanService.fetchAll(client: widget.client),
        KaryawanOptionService.fetchAll(client: widget.client),
      ]);
      final List<KaryawanItem> employees = results[0] as List<KaryawanItem>;
      final KaryawanOptionsResult master = results[1] as KaryawanOptionsResult;
      final Set<int> eligibleIds = widget.users.map((e) => e.userId).toSet();
      List<KaryawanItem> filtered = employees
          .where((e) => eligibleIds.contains(e.userId) || eligibleIds.contains(e.id))
          .toList();
      if (filtered.isEmpty && widget.users.isNotEmpty) {
        filtered = widget.users
            .map((EligibleLeaveUser u) => KaryawanItem(
                  id: u.employeeId ?? u.userId,
                  namaLengkap: u.namaLengkap.isNotEmpty ? u.namaLengkap : u.username,
                  username: u.username,
                  email: '',
                  mobileNo: '',
                  statusAktif: true,
                  nik: '',
                  userId: u.userId,
                ))
            .toList();
      }
      filtered.sort((a, b) => a.namaLengkap.toLowerCase().compareTo(b.namaLengkap.toLowerCase()));
      final List<KaryawanOption> jabatan = List<KaryawanOption>.from(master.designations)
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      if (!mounted) return;
      setState(() {
        _employees = filtered;
        _jabatanOptions = jabatan;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      final List<KaryawanItem> fallback = widget.users
          .map((EligibleLeaveUser u) => KaryawanItem(
                id: u.employeeId ?? u.userId,
                namaLengkap: u.namaLengkap.isNotEmpty ? u.namaLengkap : u.username,
                username: u.username,
                email: '',
                mobileNo: '',
                statusAktif: true,
                nik: '',
                userId: u.userId,
              ))
          .toList()
        ..sort((a, b) => a.namaLengkap.toLowerCase().compareTo(b.namaLengkap.toLowerCase()));
      setState(() {
        _employees = fallback;
        _jabatanOptions = const <KaryawanOption>[];
        _loading = false;
      });
    }
  }

  List<KaryawanItem> get _filteredEmployees {
    final String q = _searchController.text.trim().toLowerCase();
    if (q.isEmpty) return _employees;
    return _employees.where((KaryawanItem e) {
      final String nama = e.namaLengkap.toLowerCase();
      final String user = e.username.toLowerCase();
      final String nik = e.nik.toLowerCase();
      return nama.contains(q) || user.contains(q) || nik.contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final List<KaryawanItem> visibleEmployees = List<KaryawanItem>.from(_filteredEmployees);
    if (_selectedUserId != null &&
        !visibleEmployees.any((e) => (e.userId > 0 ? e.userId : e.id) == _selectedUserId)) {
      for (final KaryawanItem e in _employees) {
        final int id = e.userId > 0 ? e.userId : e.id;
        if (id == _selectedUserId) {
          visibleEmployees.insert(0, e);
          break;
        }
      }
    }

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text('Tambah SLT', style: TextStyle(fontWeight: FontWeight.w800)),
      content: SizedBox(
        width: 460,
        child: _loading
            ? const Padding(padding: EdgeInsets.symmetric(vertical: 28), child: Center(child: CircularProgressIndicator()))
            : _loadError != null
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(_loadError!, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textSecondary)),
                      const SizedBox(height: 10),
                      TextButton.icon(onPressed: _loadData, icon: const Icon(Icons.refresh_rounded), label: const Text('Coba lagi')),
                    ],
                  )
                : Form(
                    key: _formKey,
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          TextField(
                            controller: _searchController,
                            onChanged: (_) => setState(() {}),
                            decoration: InputDecoration(
                              labelText: 'Cari Karyawan',
                              hintText: 'Ketik nama karyawan',
                              prefixIcon: const Icon(Icons.search_rounded),
                              isDense: true,
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                              suffixIcon: _searchController.text.isEmpty
                                  ? null
                                  : IconButton(
                                      tooltip: 'Bersihkan pencarian',
                                      onPressed: () {
                                        _searchController.clear();
                                        setState(() {});
                                      },
                                      icon: const Icon(Icons.close_rounded),
                                    ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<int>(
                            // ignore: deprecated_member_use
                            value: _selectedUserId,
                            isExpanded: true,
                            decoration: InputDecoration(
                              labelText: 'Nama Karyawan',
                              hintText: 'Pilih karyawan',
                              prefixIcon: const Icon(Icons.person_outline_rounded),
                              isDense: true,
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            items: visibleEmployees.map((KaryawanItem e) {
                              final int value = e.userId > 0 ? e.userId : e.id;
                              final String nik = e.nik.trim();
                              final String nama = e.namaLengkap.isNotEmpty ? e.namaLengkap : e.username;
                              final String label = nik.isNotEmpty ? '$nama • $nik' : nama;
                              return DropdownMenuItem<int>(value: value, child: Text(label, overflow: TextOverflow.ellipsis));
                            }).toList(),
                            onChanged: (int? value) => setState(() => _selectedUserId = value),
                            validator: (int? value) => value == null ? 'Karyawan wajib dipilih' : null,
                          ),
                          if (visibleEmployees.isEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(
                                _searchController.text.trim().isEmpty
                                    ? 'Tidak ada karyawan yang tersedia untuk ditambahkan.'
                                    : 'Karyawan tidak ditemukan.',
                                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                              ),
                            ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String>(
                            // ignore: deprecated_member_use
                            value: _jabatanOptions.any((o) => o.name == _selectedJabatan) ? _selectedJabatan : null,
                            isExpanded: true,
                            decoration: InputDecoration(
                              labelText: 'Jabatan',
                              hintText: 'Pilih jabatan',
                              prefixIcon: const Icon(Icons.badge_outlined),
                              isDense: true,
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            items: _jabatanOptions
                                .map((KaryawanOption o) => DropdownMenuItem<String>(value: o.name, child: Text(o.name, overflow: TextOverflow.ellipsis)))
                                .toList(),
                            onChanged: _jabatanOptions.isEmpty ? null : (String? value) => setState(() => _selectedJabatan = value),
                            validator: (String? value) => (value == null || value.trim().isEmpty) ? 'Jabatan wajib dipilih' : null,
                          ),
                          if (_jabatanOptions.isEmpty)
                            const Padding(
                              padding: EdgeInsets.only(top: 8),
                              child: Text('Belum ada data jabatan. Tambahkan di Kelola Divisi & Departemen.', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                            ),
                        ],
                      ),
                    ),
                  ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      actions: <Widget>[
        OutlinedButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Batal')),
        FilledButton(
          onPressed: (_loading || _loadError != null)
              ? null
              : () {
                  if (!_formKey.currentState!.validate()) return;
                  Navigator.of(context).pop(_TambahLeaderResult(_selectedUserId!, _selectedJabatan!.trim()));
                },
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}

class _EditLeaderDialog extends StatefulWidget {
  const _EditLeaderDialog({required this.leader, this.client});

  final LeaveLeader leader;
  final http.Client? client;

  @override
  State<_EditLeaderDialog> createState() => _EditLeaderDialogState();
}

class _EditLeaderDialogState extends State<_EditLeaderDialog> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  String? _selectedJabatan;
  List<KaryawanOption> _jabatanOptions = const <KaryawanOption>[];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _selectedJabatan = widget.leader.jabatan.trim().isEmpty ? null : widget.leader.jabatan.trim();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final KaryawanOptionsResult master = await KaryawanOptionService.fetchAll(client: widget.client);
      final List<KaryawanOption> jabatan = List<KaryawanOption>.from(master.designations)
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      if (!mounted) return;
      setState(() {
        _jabatanOptions = jabatan;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _jabatanOptions = const <KaryawanOption>[];
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final List<KaryawanOption> options = List<KaryawanOption>.from(_jabatanOptions);
    final String? current = _selectedJabatan;
    if (current != null && current.isNotEmpty && !options.any((o) => o.name == current)) {
      options.insert(0, KaryawanOption(id: -1, name: current));
    }
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text('Edit SLT', style: TextStyle(fontWeight: FontWeight.w800)),
      content: SizedBox(
        width: 420,
        child: _loading
            ? const Padding(padding: EdgeInsets.symmetric(vertical: 24), child: Center(child: CircularProgressIndicator()))
            : Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    TextFormField(
                      initialValue: widget.leader.nama,
                      readOnly: true,
                      decoration: InputDecoration(
                        labelText: 'Nama SLT',
                        prefixIcon: const Icon(Icons.person_outline_rounded),
                        isDense: true,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      // ignore: deprecated_member_use
                      value: options.any((o) => o.name == _selectedJabatan) ? _selectedJabatan : null,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: 'Jabatan',
                        hintText: 'Pilih jabatan',
                        prefixIcon: const Icon(Icons.badge_outlined),
                        isDense: true,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      items: options
                          .map((KaryawanOption o) => DropdownMenuItem<String>(value: o.name, child: Text(o.name, overflow: TextOverflow.ellipsis)))
                          .toList(),
                      onChanged: options.isEmpty ? null : (String? value) => setState(() => _selectedJabatan = value),
                      validator: (String? value) => (value == null || value.trim().isEmpty) ? 'Jabatan wajib dipilih' : null,
                    ),
                    if (_jabatanOptions.isEmpty)
                      const Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: Text('Belum ada data jabatan. Tambahkan di Kelola Divisi & Departemen.', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                      ),
                  ],
                ),
              ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      actions: <Widget>[
        OutlinedButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Batal')),
        FilledButton(
          onPressed: _loading
              ? null
              : () {
                  if (!_formKey.currentState!.validate()) return;
                  Navigator.of(context).pop(_selectedJabatan!.trim());
                },
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}
