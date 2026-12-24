import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../widgets/lampiran_preview.dart';

import '../config/api_config.dart';
import '../models/lampiran_pengumuman.dart';
import '../services/app_session.dart';
import '../services/employee_request.dart';
import '../services/karyawan_service.dart';
import '../services/leave_leader_service.dart';
import '../theme/app_theme.dart';
import '../widgets/animated_empty_state.dart';
import '../widgets/app_toast.dart';
import '../widgets/glass_app_bar.dart';
import '../widgets/section_card.dart';
import '../widgets/riwayat_news_card.dart';
import '../screens/riwayat_detail_screen.dart';
import '../services/notif_badge_service.dart';

const List<String> _perfStatusApis = <String>[
  'submitted',
  'on_reviewed',
  'feedback',
  'need_revise',
  'revised',
  'need_action',
  'approved',
  'rejected',
  'completed',
  'not_completed',
];

const List<String> _perfStatusLabels = <String>[
  'Submitted',
  'On Reviewed',
  'Feedback',
  'Need Revise',
  'Revised',
  'Need Action',
  'Approved',
  'Rejected',
  'Completed',
  'Not Completed',
];

String _perfLabel(String api) {
  final String key = api.toLowerCase().trim();
  final int i = _perfStatusApis.indexOf(key);
  if (i >= 0) return _perfStatusLabels[i];
  if (key.isEmpty) return '-';
  return key[0].toUpperCase() + key.substring(1).replaceAll('_', ' ');
}

Color _perfColor(String api) {
  switch (api.toLowerCase().trim()) {
    case 'submitted':
      return const Color(0xFF607D8B);
    case 'on_reviewed':
      return AppColors.blue;
    case 'feedback':
      return const Color(0xFF5C6BC0);
    case 'need_revise':
      return AppColors.warning;
    case 'revised':
      return const Color(0xFF14B8A6);
    case 'need_action':
      return const Color(0xFFD97706);
    case 'approved':
      return AppColors.success;
    case 'rejected':
      return AppColors.danger;
    case 'completed':
      return const Color(0xFF047857);
    case 'not_completed':
      return const Color(0xFF8D6E63);
    default:
      return AppColors.textSecondary;
  }
}

bool _truthy(dynamic v) {
  if (v is bool) return v;
  if (v is num) return v == 1;
  final String s = (v ?? '').toString().trim().toLowerCase();
  return s == 'true' || s == '1' || s == 'yes';
}

bool _needsRevision(String api) {
  final String s = api.toLowerCase().trim();
  return s == 'feedback' || s == 'need_revise' || s == 'need_action' || s == 'rejected';
}

bool _reviewRequiresNotes(String api) {
  final String s = api.toLowerCase().trim();
  return _needsRevision(s) || s == 'not_completed';
}

String _pick(Map<String, dynamic> map, List<String> keys) {
  for (final String k in keys) {
    final String v = (map[k] ?? '').toString().trim();
    if (v.isNotEmpty && v.toLowerCase() != 'null') return v;
  }
  return '';
}

/// Pemilik pengajuan (karyawan maupun Head) dapat langsung membalas. Karyawan
/// yang ditunjuk Head membaca lampirannya dahulu sebelum membalas.
bool bolehBalasPerformance(
  Map<String, dynamic> item, {
  required int? employeeId,
  required bool sudahUnduh,
}) {
  final int pemilik = int.tryParse('${item['employee_id']}') ?? 0;
  return sudahUnduh || (pemilik > 0 && pemilik == employeeId);
}

List<Map<String, dynamic>> _asComments(dynamic raw) {
  if (raw is List) return raw.whereType<Map<String, dynamic>>().toList();
  return <Map<String, dynamic>>[];
}

class PerformanceManagementScreen extends StatefulWidget {
  const PerformanceManagementScreen({super.key});

  @override
  State<PerformanceManagementScreen> createState() => _PerformanceManagementScreenState();
}

class _PerformanceManagementScreenState extends State<PerformanceManagementScreen> {
  bool _isLoading = true;
  String? _error;
  bool _isHr = false;
  bool _isLeader = false;
  bool _canReview = false;
  int? _employeeId;
  int _tab = 0;
  String _statusFilter = 'all';
  final Set<int> _downloadedIds = <int>{};
  List<Map<String, dynamic>> _myList = <Map<String, dynamic>>[];
  List<Map<String, dynamic>> _reviewList = <Map<String, dynamic>>[];

  @override
  void initState() {
    super.initState();
    NotifBadgeService.tandaiDibaca('performance');
    _init();
  }

  Future<void> _init() async {
    final String? role = await AppSession.resolveRole();
    await AppSession.resolveIsLeaveLeader();
    if (!mounted) return;
    setState(() {
      _isHr = AppSession.isHrRole(role);
      _isLeader = AppSession.isLeader;
      _canReview = _isLeader && !_isHr;
      _tab = (_isLeader && !_isHr) ? 1 : 0;
    });
    _employeeId = await AppSession.currentEmployeeId();
    await _loadDownloadedIds();
    await _loadData();
  }

  Future<void> _loadDownloadedIds() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final int uid = AppSession.userId ?? 0;
      final List<String> raw = prefs.getStringList('perf_downloaded_${uid}_ids') ?? const <String>[];
      _downloadedIds
        ..clear()
        ..addAll(raw.map((String e) => int.tryParse(e) ?? 0).where((int e) => e > 0));
    } catch (_) {}
  }

  Future<void> _markDownloaded(int id) async {
    if (id <= 0 || _downloadedIds.contains(id)) return;
    setState(() => _downloadedIds.add(id));
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final int uid = AppSession.userId ?? 0;
      await prefs.setStringList(
        'perf_downloaded_${uid}_ids',
        _downloadedIds.map((int e) => e.toString()).toList(),
      );
    } catch (_) {}
  }

  bool _isDownloaded(Map<String, dynamic> item) {
    final int id = int.tryParse('${item['id']}') ?? 0;
    return id > 0 && _downloadedIds.contains(id);
  }

  bool _bolehBalas(Map<String, dynamic> item) => bolehBalasPerformance(
        item,
        employeeId: _employeeId,
        sudahUnduh: _isDownloaded(item),
      );

  // Semua karyawan non-HR boleh mengajukan performance, termasuk Head/Atasan Divisi yang
  // mungkin belum terdaftar sebagai leave leader.
  bool _canSubmitPerformance() => !_isHr;

  Future<void> _loadData() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final String? token = await AppSession.resolveToken();
      final int? emp = _isHr ? null : _employeeId;
      final Uri myUri = EmployeeRequest.performanceManagementUri(
        employeeId: emp,
      );
      final http.Response myRes = await http
          .get(myUri, headers: ApiConfig.authHeaders(token))
          .timeout(const Duration(seconds: 20));
      if (!mounted) return;
      if (myRes.statusCode != 200) {
        setState(() {
          _error = 'Gagal memuat performance (HTTP ${myRes.statusCode})';
          _isLoading = false;
        });
        return;
      }
      List<Map<String, dynamic>> review = <Map<String, dynamic>>[];
      if (_canReview) {
        final Uri revUri = EmployeeRequest.performanceManagementUri(
          employeeId: emp,
          reviewScope: true,
        );
        final http.Response revRes = await http
            .get(revUri, headers: ApiConfig.authHeaders(token))
            .timeout(const Duration(seconds: 20));
        if (revRes.statusCode == 200) review = _parseList(revRes.body);
      }
      setState(() {
        _myList = _parseList(myRes.body);
        _reviewList = review;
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

  List<Map<String, dynamic>> _parseList(String body) {
    try {
      final dynamic decoded = jsonDecode(body);
      dynamic raw = decoded;
      if (decoded is Map<String, dynamic>) {
        raw = decoded['data'] ??
            decoded['pengajuan'] ??
            decoded['result'] ??
            decoded['items'];
      }
      if (raw is List) return raw.whereType<Map<String, dynamic>>().toList();
    } catch (_) {}
    return <Map<String, dynamic>>[];
  }

  List<Map<String, dynamic>> get _activeList =>
      _tab == 0 ? _myList : _reviewList;

  String _statusKey(Map<String, dynamic> item) =>
      (item['status'] ?? '').toString().toLowerCase().trim();

  Map<String, int> _statusCounts(List<Map<String, dynamic>> list) {
    final Map<String, int> counts = <String, int>{
      for (final String api in _perfStatusApis) api: 0,
    };
    for (final Map<String, dynamic> item in list) {
      final String key = _statusKey(item);
      if (counts.containsKey(key)) counts[key] = counts[key]! + 1;
    }
    return counts;
  }

  int _countFor(List<String> apis, Map<String, int> counts) =>
      apis.fold<int>(0, (int sum, String api) => sum + (counts[api] ?? 0));

  List<Map<String, dynamic>> get _visibleList {
    final List<Map<String, dynamic>> list = _activeList;
    if (_statusFilter == 'all') return list;
    return list
        .where((Map<String, dynamic> item) => _statusKey(item) == _statusFilter)
        .toList();
  }

  Future<bool> _postJson(Map<String, dynamic> body, String successMsg) async {
    try {
      final String? token = await AppSession.resolveToken();
      final http.Response res = await http
          .post(
            ApiConfig.uri('performance_management.php'),
            headers: ApiConfig.authHeaders(token),
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 20));
      if (res.statusCode >= 200 && res.statusCode < 300) {
        AppToast.success(successMsg);
        return true;
      }
      String msg = 'Gagal (HTTP ${res.statusCode})';
      try {
        final dynamic d = jsonDecode(res.body);
        if (d is Map<String, dynamic>) {
          final String m = (d['message'] ?? d['error'] ?? '').toString().trim();
          if (m.isNotEmpty) msg = m;
        }
      } catch (_) {}
      AppToast.error(msg);
    } catch (_) {
      AppToast.error('Gagal terhubung ke server');
    }
    return false;
  }

  Future<void> _openFile(String raw) =>
      LampiranViewer.buka(context, sumber: raw, namaFile: 'Lampiran Kinerja');

  Future<void> _openAjukan() async {
    if (!_canSubmitPerformance()) {
      AppToast.warning('HR tidak dapat mengajukan performance.');
      return;
    }
    if (_employeeId == null || _employeeId! <= 0) {
      _employeeId = await AppSession.currentEmployeeId();
    }
    if (_employeeId == null || _employeeId! <= 0) {
      AppToast.warning('Identitas karyawan tidak ditemukan. Pastikan akun terhubung ke data karyawan.');
      return;
    }
    // Tujuan hanya head divisi pengguna sendiri.
    final List<_TargetOption> targets;
    try {
      final LeaveLeadersResult result =
          await LeaveLeaderService.fetch(milikSaya: true);
      final int? saya = await AppSession.resolveUserId();
      targets = <_TargetOption>[
        for (final LeaveLeader leader
            in LeaveLeaderService.tanpaDiriSendiri(result.leaders, saya))
          if (leader.isHeadDivisi != false)
            _TargetOption(
              id: leader.userId,
              name: leader.nama,
              jabatan: leader.jabatan,
            ),
      ];
    } catch (_) {
      AppToast.error('Gagal memuat Head/Atasan Divisi. Coba lagi.');
      return;
    }
    if (!mounted) return;
    if (targets.isEmpty) {
      AppToast.warning('Head/Atasan Divisi Anda belum ditetapkan. Hubungi HR.');
      return;
    }
    final bool? saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext ctx) => _PerformanceFormSheet(
        employeeId: _employeeId!,
        targets: targets,
      ),
    );
    if (saved == true && mounted) {
      // Tampilkan pengajuan yang baru dikirim, juga bagi Head yang membuka tab review.
      setState(() {
        _tab = 0;
        _statusFilter = 'all';
      });
      await _loadData();
      AppToast.success('Pengajuan performance terkirim');
    }
  }

  bool _isVideoFile(PlatformFile file) {
    final String ext = (file.extension ?? '').toLowerCase().trim();
    if (const <String>{'mp4', 'mov', 'avi', 'mkv', 'webm', '3gp', 'm4v', 'mpeg', 'mpg'}.contains(ext)) {
      return true;
    }
    final String lower = file.name.toLowerCase();
    return lower.endsWith('.mp4') || lower.endsWith('.mov') || lower.endsWith('.avi') ||
        lower.endsWith('.mkv') || lower.endsWith('.webm') || lower.endsWith('.3gp') ||
        lower.endsWith('.m4v') || lower.endsWith('.mpeg') || lower.endsWith('.mpg');
  }

  Future<List<PlatformFile>> _pickFiles({bool rejectVideo = false}) async {
    try {
      final FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.any,
        allowMultiple: true,
        withData: kIsWeb,
      );
      if (result != null && result.files.isNotEmpty) {
        final List<PlatformFile> files = result.files;
        if (rejectVideo) {
          final List<PlatformFile> videos = files.where(_isVideoFile).toList();
          if (videos.isNotEmpty) {
            AppToast.warning('Lampiran video tidak diperbolehkan');
            return const <PlatformFile>[];
          }
        }
        return files;
      }
    } catch (_) {
      AppToast.error('Gagal memilih file');
    }
    return const <PlatformFile>[];
  }

  Future<void> _downloadSubmission(Map<String, dynamic> item) async {
    final dynamic attachmentsRaw = item['attachments'];
    final List<LampiranPengumuman> items = LampiranPengumuman.listFromJsonValue(attachmentsRaw);
    LampiranPengumuman? target = items.isNotEmpty ? items.first : null;
    if (target == null) {
      final String fileUrl = _pick(item, <String>['file_url', 'attachment', 'url', 'file', 'path', 'lampiran']);
      final String fileName = _pick(item, <String>['file_name', 'attachment_name', 'nama_file', 'name']);
      if (fileUrl.isNotEmpty) {
        target = LampiranPengumuman.fromJsonValue(<String, dynamic>{'url': fileUrl, 'name': fileName});
      }
    }
    if (target == null) {
      AppToast.warning('Lampiran tidak tersedia');
      return;
    }
    await LampiranPreview.unduh(target, context: context);
    await _markDownloaded(int.tryParse('${item['id']}') ?? 0);
  }

  Future<void> _openReply(Map<String, dynamic> item) async {
    if (!_bolehBalas(item)) {
      AppToast.warning('Silakan unduh lampiran terlebih dahulu sebelum membalas');
      return;
    }
    final int id = int.tryParse('${item['id']}') ?? 0;
    if (id <= 0) return;
    final TextEditingController controller = TextEditingController();
    List<PlatformFile> files = <PlatformFile>[];
    bool sending = false;
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, StateSetter setLocal) => AlertDialog(
          title: const Text('Balas ke Head/Atasan Divisi'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                TextField(
                  controller: controller,
                  maxLines: 4,
                  decoration: const InputDecoration(labelText: 'Penjelasan'),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: sending
                      ? null
                      : () async {
                          final List<PlatformFile> picked = await _pickFiles(rejectVideo: true);
                          if (picked.isNotEmpty) setLocal(() => files = picked);
                        },
                  icon: const Icon(Icons.attach_file, size: 16),
                  label: Text(files.isEmpty ? 'Pilih Foto/Dokumen' : '${files.length} file dipilih'),
                ),
                if (files.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      files.map((PlatformFile f) => f.name).join(', '),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                    ),
                  ),
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(onPressed: sending ? null : () => Navigator.pop(ctx, false), child: const Text('Batal')),
            FilledButton(
              onPressed: sending
                  ? null
                  : () async {
                      final String text = controller.text.trim();
                      if (text.isEmpty) {
                        AppToast.warning('Penjelasan wajib diisi');
                        return;
                      }
                      setLocal(() => sending = true);
                      try {
                        final String? token = await AppSession.resolveToken();
                        final http.MultipartRequest request = http.MultipartRequest(
                          'POST',
                          ApiConfig.uri('performance_management.php'),
                        )..headers.addAll(ApiConfig.authHeadersMultipart(token));
                        final Map<String, dynamic> body = <String, dynamic>{
                          'action': 'resubmit',
                          'id': id,
                          'komentar': text,
                          'explanation': text,
                          'penjelasan': text,
                          'attachment_name': files.map((PlatformFile f) => f.name).join(', '),
                        };
                        body.forEach((String k, dynamic v) => request.fields[k] = v.toString());
                        for (final PlatformFile file in files) {
                          await EmployeeRequest.attachPlatformFile(
                            request,
                            file,
                            fieldNames: const <String>['file[]'],
                          );
                        }
                        final http.StreamedResponse resp = await request.send().timeout(const Duration(seconds: 120));
                        final String respBody = await resp.stream.bytesToString();
                        dynamic decoded;
                        try { decoded = jsonDecode(respBody); } catch (_) { decoded = null; }
                        final bool success = EmployeeRequest.multipartSucceeded(resp.statusCode, decoded);
                        if (success) {
                          if (ctx.mounted) Navigator.pop(ctx, true);
                        } else {
                          AppToast.error(EmployeeRequest.responseMessage(decoded, 'Gagal mengirim balasan (HTTP ${resp.statusCode})'));
                          setLocal(() => sending = false);
                        }
                      } catch (_) {
                        AppToast.error('Gagal terhubung ke server');
                        setLocal(() => sending = false);
                      }
                    },
              child: sending
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Kirim'),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    if (ok == true) {
      AppToast.success('Balasan terkirim');
      await _loadData();
    }
  }

  Future<void> _openReview(Map<String, dynamic> item) async {
    final int id = int.tryParse('${item['id']}') ?? 0;
    if (id <= 0) return;
    final String current = (item['status'] ?? 'on_reviewed').toString();
    final String fileUrl = _pick(item, <String>['file_url', 'attachment', 'url', 'file', 'path', 'lampiran']);
    final Map<String, dynamic>? result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (BuildContext ctx) => _ReviewDialog(
        initialStatus: current,
        fileUrl: fileUrl,
        onOpen: _openFile,
      ),
    );
    if (result == null) return;
    final bool ok = await _postJson(
      EmployeeRequest.performanceReviewBody(
        id: id,
        status: result['status'] as String,
        reviewerNotes: result['notes'] as String,
      ),
      'Status diperbarui',
    );
    if (ok) await _loadData();
  }

  Future<void> _openAssignTarget(Map<String, dynamic> item) async {
    final int id = int.tryParse('${item['id']}') ?? 0;
    if (id <= 0) return;
    List<KaryawanItem> employees = <KaryawanItem>[];
    try {
      employees = await KaryawanService.fetchAll();
    } catch (_) {
      if (mounted) AppToast.error('Gagal memuat daftar karyawan');
      return;
    }
    if (!mounted) return;
    employees = employees.where((KaryawanItem e) => e.statusAktif).toList();
    if (employees.isEmpty) {
      AppToast.warning('Belum ada karyawan tersedia');
      return;
    }
    int? selected;
    final int? chosen = await showDialog<int>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, StateSetter setLocal) => AlertDialog(
          title: const Text('Pilih Karyawan Tujuan'),
          content: DropdownButtonFormField<int>(
            initialValue: selected,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Karyawan'),
            items: employees
                .map(
                  (KaryawanItem e) => DropdownMenuItem<int>(
                    value: e.id,
                    child: Text(e.namaLengkap, overflow: TextOverflow.ellipsis),
                  ),
                )
                .toList(),
            onChanged: (int? v) => setLocal(() => selected = v),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: selected == null
                  ? null
                  : () => Navigator.pop(ctx, selected),
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
    if (chosen == null || !mounted) return;
    final bool ok = await _postJson(
      <String, dynamic>{
        'action': 'assign_target',
        'id': id,
        'target_employee_id': chosen,
      },
      'Karyawan tujuan berhasil dipilih',
    );
    if (ok) await _loadData();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const GlassAppBar(title: Text('Performance Management')),
      floatingActionButton: _canSubmitPerformance()
          ? FloatingActionButton.extended(
              onPressed: _openAjukan,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Ajukan Performance'),
            )
          : null,
      body: SafeArea(
        top: false,
        child: Column(
          children: <Widget>[
            _buildStatusSummary(),
            if (_canReview) _buildTabs(),
            Expanded(child: _buildBody()),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusSummary() {
    final List<Map<String, dynamic>> list = _activeList;
    final Map<String, int> counts = _statusCounts(list);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
      child: SectionCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            _buildSummaryHeader(list.length),
            const SizedBox(height: 12),
            _buildPillarRow(counts),
            const SizedBox(height: 12),
            _buildStatusDropdown(counts, list.length),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryHeader(int total) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        const Text(
          'Status Pengajuan',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: AppColors.pending.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.pending.withValues(alpha: 0.45)),
          ),
          child: Text(
            'Total: $total',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPillarRow(Map<String, int> counts) {
    return Row(
      children: <Widget>[
        Expanded(
          child: _StatusCount(
            label: 'Proses',
            count: _countFor(<String>['submitted', 'on_reviewed', 'revised'], counts),
            color: AppColors.blue,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _StatusCount(
            label: 'Revisi / Aksi',
            count: _countFor(
              <String>['feedback', 'need_revise', 'need_action'],
              counts,
            ),
            color: AppColors.warning,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _StatusCount(
            label: 'Keputusan',
            count: _countFor(
              <String>['approved', 'rejected', 'completed', 'not_completed'],
              counts,
            ),
            color: AppColors.success,
          ),
        ),
      ],
    );
  }

  Widget _buildStatusDropdown(Map<String, int> counts, int total) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const Text(
          'Rincian Status',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 6),
        DropdownButtonFormField<String>(
          initialValue: _statusFilter,
          isExpanded: true,
          decoration: InputDecoration(
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          ),
          items: <DropdownMenuItem<String>>[
            DropdownMenuItem<String>(
              value: 'all',
              child: _StatusOptionTile(
                label: 'Semua Status',
                color: AppColors.primary,
                count: total,
              ),
            ),
            for (int i = 0; i < _perfStatusApis.length; i++)
              DropdownMenuItem<String>(
                value: _perfStatusApis[i],
                child: _StatusOptionTile(
                  label: _perfStatusLabels[i],
                  color: _perfColor(_perfStatusApis[i]),
                  count: counts[_perfStatusApis[i]] ?? 0,
                ),
              ),
          ],
          onChanged: (String? value) {
            if (value == null) return;
            setState(() => _statusFilter = value);
          },
        ),
      ],
    );
  }

  Widget _buildTabs() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Row(
        children: <Widget>[
          Expanded(
            child: ChoiceChip(
              label: const Text('Pengajuan Saya'),
              selected: _tab == 0,
              onSelected: (bool _) => setState(() => _tab = 0),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: ChoiceChip(
              label: const Text('Perlu Review Head/Atasan Divisi'),
              selected: _tab == 1,
              onSelected: (bool _) => setState(() => _tab = 1),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return Center(child: Text(_error!));
    final List<Map<String, dynamic>> list = _visibleList;
    if (list.isEmpty) {
      return const Center(
        child: AnimatedEmptyState(
          message: 'Masih kosong nihhh',
          description: 'Belum ada pengajuan performance untuk status ini.',
          emoji: '😕',
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView.builder(
        padding: const EdgeInsets.only(top: 6, bottom: 96),
        itemCount: list.length,
        itemBuilder: (BuildContext context, int index) {
          final Map<String, dynamic> item = list[index];
          final bool ownerView = _tab == 0 && !_isHr;
          final bool canReply = ownerView && _bolehBalas(item);
          return _PerformanceCard(
            item: item,
            ownerView: ownerView,
            canReview: _canReview && _truthy(item['can_review']),
            onOpenFile: _openFile,
            onResubmit: null,
            onComment: () => _openReply(item),
            onReview: () => _openReview(item),
            onDownload: () => _downloadSubmission(item),
            canReply: canReply,
            canAssign: _canReview && _truthy(item['can_assign']),
            onAssign: () => _openAssignTarget(item),
          );
        },
      ),
    );
  }
}

class _StatusCount extends StatelessWidget {
  const _StatusCount({
    required this.label,
    required this.count,
    required this.color,
  });

  final String label;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            count.toString(),
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusOptionTile extends StatelessWidget {
  const _StatusOptionTile({
    required this.label,
    required this.color,
    required this.count,
  });

  final String label;
  final Color color;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            label,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12.5, color: AppColors.textPrimary),
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            '$count',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ),
      ],
    );
  }
}

class _PerformanceCard extends StatelessWidget {
  const _PerformanceCard({
    required this.item,
    required this.ownerView,
    required this.canReview,
    required this.onOpenFile,
    required this.onResubmit,
    required this.onComment,
    required this.onReview,
    required this.onDownload,
    required this.canReply,
    required this.canAssign,
    required this.onAssign,
  });

  final Map<String, dynamic> item;
  final bool ownerView;
  final bool canReview;
  final Future<void> Function(String) onOpenFile;
  final VoidCallback? onResubmit;
  final VoidCallback onComment;
  final VoidCallback onReview;
  final VoidCallback onDownload;
  final bool canReply;
  final bool canAssign;
  final VoidCallback onAssign;

  @override
  Widget build(BuildContext context) {
    final String status = (item['status'] ?? 'submitted').toString();
    final String title = _pick(item, <String>['judul', 'title']);
    final String atasan = _pick(item, <String>['atasan_tujuan', 'atasan', 'slt_name', 'reviewer_name', 'nama_atasan']);
    final String targetName = _pick(item, <String>['target_employee_name', 'karyawan_tujuan', 'target_name']);
    final String periode = _pick(item, <String>['periode', 'period']);
    final String deskripsi = _pick(item, <String>['deskripsi', 'description']);
    final String fileUrl = _pick(item, <String>['file_url', 'attachment', 'url', 'file', 'path', 'lampiran']);
    final String date = _pick(item, <String>['created_at', 'tanggal', 'submitted_at']);
    final List<Map<String, dynamic>> comments = _asComments(item['comments']);
    final dynamic attachmentsRaw = item['attachments'];
    final bool adaLampiran =
        LampiranPengumuman.listFromJsonValue(attachmentsRaw).isNotEmpty;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: RiwayatNewsCard(
        category: 'PERFORMANCE',
        title: title.isEmpty ? 'Performance' : title,
        subtitle: deskripsi.isNotEmpty ? deskripsi : (periode.isNotEmpty ? 'Periode: $periode' : 'Laporan kinerja'),
        dateLabel: RiwayatDetailScreen.formatDate(date),
        statusLabel: _perfLabel(status),
        statusColor: _perfColor(status),
        author: atasan.isNotEmpty ? atasan : 'Head/Atasan Divisi',
        onTap: () {
          Navigator.push(context, MaterialPageRoute<void>(builder: (_) => RiwayatDetailScreen(
            processPendingSubtitle: 'Menunggu persetujuan Head/Atasan Divisi',
            processReplyTitle: 'BALASAN HEAD/ATASAN DIVISI',
            processReplyActor: 'Head/Atasan Divisi',
            title: title.isEmpty ? 'Performance' : title,
            category: 'Performance',
            dateLabel: RiwayatDetailScreen.formatDate(date),
            statusLabel: _perfLabel(status),
            statusColor: _perfColor(status),
            author: atasan.isNotEmpty ? atasan : 'Head/Atasan Divisi',
            description: deskripsi,
            attachment: adaLampiran
                ? LampiranDaftar(value: attachmentsRaw, showDownload: false, showShare: true, showTitle: false)
                : null,
            items: <RiwayatDetailItem>[
              if (periode.isNotEmpty) RiwayatDetailItem(label: 'Periode', value: periode),
              if (atasan.isNotEmpty) RiwayatDetailItem(label: 'Atasan', value: atasan),
              if (targetName.isNotEmpty)
                RiwayatDetailItem(label: 'Karyawan Tujuan', value: targetName),
              RiwayatDetailItem(label: 'Status', value: _perfLabel(status)),
              for (final Map<String, dynamic> c in comments)
                RiwayatDetailItem(label: 'Komentar ${_pick(c, <String>['nama','nama_lengkap','user_name','name','slt_name'])}', value: _pick(c, <String>['komentar','comment','isi','catatan','message'])),
            ],
            actions: <Widget>[
              if (fileUrl.isNotEmpty || adaLampiran)
                OutlinedButton.icon(
                  onPressed: () { Navigator.pop(context); onDownload(); },
                  icon: const Icon(Icons.download_rounded, size: 16),
                  label: const Text('Unduh Lampiran'),
                ),
              if (canAssign)
                FilledButton.icon(
                  onPressed: () { Navigator.pop(context); onAssign(); },
                  icon: const Icon(Icons.person_search_outlined, size: 16),
                  label: const Text('Pilih Karyawan Tujuan'),
                ),
              if (canReply)
                FilledButton.icon(
                  onPressed: () { Navigator.pop(context); onComment(); },
                  icon: const Icon(Icons.reply_rounded, size: 16),
                  label: const Text('Balas ke Head/Atasan Divisi'),
                ),
              if (canReview)
                FilledButton.icon(
                  onPressed: () { Navigator.pop(context); onReview(); },
                  icon: const Icon(Icons.rate_review_outlined, size: 16),
                  label: const Text('Beri Status'),
                ),
            ],
          )));
        },
        trailing: canReview ? IconButton(padding: EdgeInsets.zero, visualDensity: VisualDensity.compact, tooltip: 'Review', icon: const Icon(Icons.rate_review_outlined, size: 18, color: AppColors.textSecondary), onPressed: onReview) : null,
      ),
    );
  }
}

class _ReviewDialog extends StatefulWidget {
  const _ReviewDialog({
    required this.initialStatus,
    required this.fileUrl,
    required this.onOpen,
  });

  final String initialStatus;
  final String fileUrl;
  final Future<void> Function(String) onOpen;

  @override
  State<_ReviewDialog> createState() => _ReviewDialogState();
}

class _ReviewDialogState extends State<_ReviewDialog> {
  late String _status;
  final TextEditingController _notes = TextEditingController();

  @override
  void initState() {
    super.initState();
    final String key = widget.initialStatus.toLowerCase().trim();
    const List<String> allowed = <String>['need_revise', 'approved', 'feedback', 'need_action'];
    _status = allowed.contains(key) ? key : 'feedback';
  }

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  void _submit() {
    final String notes = _notes.text.trim();
    if (_reviewRequiresNotes(_status) && notes.isEmpty) {
      AppToast.warning('Catatan wajib diisi untuk status ini');
      return;
    }
    Navigator.pop(context, <String, dynamic>{'status': _status, 'notes': notes});
  }

  @override
  Widget build(BuildContext context) {
    const List<String> reviewApis = <String>['need_revise', 'approved', 'feedback', 'need_action'];
    return AlertDialog(
      title: const Text('Beri Status'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            DropdownButtonFormField<String>(
              initialValue: _status,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Status'),
              items: <DropdownMenuItem<String>>[
                for (final String api in reviewApis)
                  DropdownMenuItem<String>(
                    value: api,
                    child: Text(_perfLabel(api)),
                  ),
              ],
              onChanged: (String? v) {
                if (v != null) setState(() => _status = v);
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _notes,
              maxLines: 4,
              decoration: const InputDecoration(labelText: 'Catatan / Komentar Head/Atasan Divisi'),
            ),
            if (widget.fileUrl.isNotEmpty) ...<Widget>[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => widget.onOpen(widget.fileUrl),
                icon: const Icon(Icons.attach_file, size: 16),
                label: const Text('Unduh Lampiran'),
              ),
            ],
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Batal')),
        FilledButton(onPressed: _submit, child: const Text('Simpan')),
      ],
    );
  }
}

class _PerformanceFormSheet extends StatefulWidget {
  const _PerformanceFormSheet({required this.employeeId, required this.targets});

  final int employeeId;
  final List<_TargetOption> targets;

  @override
  State<_PerformanceFormSheet> createState() => _PerformanceFormSheetState();
}

class _PerformanceFormSheetState extends State<_PerformanceFormSheet> {
  final TextEditingController _periode = TextEditingController();
  final TextEditingController _judul = TextEditingController();
  final TextEditingController _deskripsi = TextEditingController();
  late int _atasanId;
  List<PlatformFile> _files = <PlatformFile>[];
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _atasanId = widget.targets.length == 1 ? widget.targets.first.id : 0;
  }

  _TargetOption? get _targetTerpilih {
    for (final _TargetOption target in widget.targets) {
      if (target.id == _atasanId) return target;
    }
    return null;
  }

  Future<void> _pilihAtasan() async {
    final _TargetOption? hasil = await showModalBottomSheet<_TargetOption>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _PilihAtasanSheet(
        targets: widget.targets,
        selectedId: _atasanId,
      ),
    );
    if (hasil == null || !mounted) return;
    setState(() => _atasanId = hasil.id);
  }

  @override
  void dispose() {
    _periode.dispose();
    _judul.dispose();
    _deskripsi.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final String periode = _periode.text.trim();
    if (_atasanId <= 0) {
      AppToast.warning('Pilih Head/Atasan Divisi terlebih dahulu');
      return;
    }
    if (_judul.text.trim().isEmpty) {
      AppToast.warning('Judul laporan wajib diisi');
      return;
    }
    if (_files.isEmpty) {
      AppToast.warning('Silakan lampirkan file kinerja');
      return;
    }
    final bool hasVideo = _files.any((PlatformFile f) {
      final String ext = (f.extension ?? '').toLowerCase().trim();
      if (const <String>{'mp4','mov','avi','mkv','webm','3gp','m4v','mpeg','mpg'}.contains(ext)) return true;
      final String n = f.name.toLowerCase();
      return n.endsWith('.mp4') || n.endsWith('.mov') || n.endsWith('.avi') || n.endsWith('.mkv') || n.endsWith('.webm') || n.endsWith('.3gp') || n.endsWith('.m4v') || n.endsWith('.mpeg') || n.endsWith('.mpg');
    });
    if (hasVideo) {
      AppToast.warning('Lampiran video tidak diperbolehkan');
      return;
    }
    setState(() => _sending = true);
    try {
      final String? token = await AppSession.resolveToken();
      final http.MultipartRequest request =
          http.MultipartRequest('POST', ApiConfig.uri('performance_management.php'))
            ..headers.addAll(ApiConfig.authHeadersMultipart(token));
      final Map<String, dynamic> body = EmployeeRequest.performanceCreateBody(
        employeeId: widget.employeeId,
        atasanTujuanId: _atasanId,
        periode: periode,
        periodLabel: periode,
        judul: _judul.text.trim(),
        deskripsi: _deskripsi.text.trim(),
        attachmentName: _files.map((PlatformFile f) => f.name).join(', '),
      );
      body.forEach((String k, dynamic v) => request.fields[k] = v.toString());
      for (final PlatformFile file in _files) {
        try {
          await EmployeeRequest.attachPlatformFile(
            request,
            file,
            fieldNames: const <String>['file[]'],
          );
        } catch (_) {
          AppToast.error('Gagal membaca file ${file.name}. Pilih ulang file tersebut.');
          return;
        }
      }
      final http.StreamedResponse response =
          await request.send().timeout(const Duration(seconds: 120));
      final String respBody = await response.stream.bytesToString();
      dynamic decoded;
      try {
        decoded = jsonDecode(respBody);
      } catch (_) {
        decoded = null;
      }
      final bool ok = EmployeeRequest.multipartSucceeded(
        response.statusCode,
        decoded,
      );
      if (ok) {
        if (mounted) Navigator.pop(context, true);
      } else {
        AppToast.error(
          EmployeeRequest.responseMessage(
            decoded,
            'Gagal mengirim pengajuan (HTTP ${response.statusCode})',
          ),
        );
      }
    } catch (_) {
      AppToast.error('Gagal terhubung ke server');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  InputDecoration _dec(String label) => InputDecoration(
        labelText: label,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      );

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text(
              'Ajukan Performance',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
            ),
            const SizedBox(height: 16),
            _buildAtasanField(),
            const SizedBox(height: 12),
            TextField(controller: _periode, decoration: _dec('Periode (mis. 2026-Q3)')),
            const SizedBox(height: 12),
            TextField(controller: _judul, decoration: _dec('Judul Laporan Kinerja')),
            const SizedBox(height: 12),
            TextField(
              controller: _deskripsi,
              maxLines: 3,
              decoration: _dec('Deskripsi'),
            ),
            const SizedBox(height: 12),
            _buildFileField(),
            const SizedBox(height: 20),
            _buildActions(),
          ],
        ),
      ),
    );
  }

  Widget _buildAtasanField() {
    final _TargetOption? terpilih = _targetTerpilih;
    return InkWell(
      onTap: _pilihAtasan,
      borderRadius: BorderRadius.circular(12),
      child: InputDecorator(
        decoration: _dec('Head/Atasan Divisi').copyWith(
          prefixIcon: const Icon(Icons.person_search_outlined),
          suffixIcon: const Icon(Icons.search_rounded),
        ),
        child: Text(
          terpilih == null ? 'Pilih Head/Atasan Divisi' : terpilih.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 14,
            color: terpilih == null
                ? AppColors.textSecondary
                : AppColors.textPrimary,
          ),
        ),
      ),
    );
  }

  Widget _buildFileField() {
    return LampiranPicker(
      label: 'Lampiran Foto / Dokumen Kinerja',
      hint: 'Foto dan semua jenis dokumen diperbolehkan. Video tidak diperbolehkan.',
      onChanged: (List<PlatformFile> files) => setState(() => _files = files),
    );
  }

  Widget _buildActions() {
    return Row(
      children: <Widget>[
        Expanded(
          child: OutlinedButton(
            onPressed: _sending ? null : () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: FilledButton(
            onPressed: _sending ? null : _submit,
            child: _sending
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Kirim'),
          ),
        ),
      ],
    );
  }
}

class _TargetOption {
  const _TargetOption({
    required this.id,
    required this.name,
    this.jabatan = '',
  });

  final int id;
  final String name;
  final String jabatan;
}

class _PilihAtasanSheet extends StatefulWidget {
  const _PilihAtasanSheet({required this.targets, this.selectedId});

  final List<_TargetOption> targets;
  final int? selectedId;

  @override
  State<_PilihAtasanSheet> createState() => _PilihAtasanSheetState();
}

class _PilihAtasanSheetState extends State<_PilihAtasanSheet> {
  final TextEditingController _cari = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _cari.dispose();
    super.dispose();
  }

  List<_TargetOption> get _filtered {
    final String q = _query.trim().toLowerCase();
    if (q.isEmpty) return widget.targets;
    return widget.targets
        .where(
          (_TargetOption t) =>
              t.name.toLowerCase().contains(q) ||
              t.jabatan.toLowerCase().contains(q),
        )
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final double inset = MediaQuery.of(context).viewInsets.bottom;
    final List<_TargetOption> tampil = _filtered;
    return Padding(
      padding: EdgeInsets.only(bottom: inset),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.65,
        child: Column(
          children: <Widget>[
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(top: 10),
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 8, 8),
              child: Row(
                children: <Widget>[
                  const Expanded(
                    child: Text(
                      'Pilih Head/Atasan Divisi',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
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
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: TextField(
                controller: _cari,
                autofocus: true,
                onChanged: (String value) => setState(() => _query = value),
                decoration: InputDecoration(
                  hintText: 'Cari nama atau jabatan...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Bersihkan',
                          onPressed: () {
                            _cari.clear();
                            setState(() => _query = '');
                          },
                          icon: const Icon(Icons.close_rounded),
                        ),
                ),
              ),
            ),
            const Divider(height: 1, color: AppColors.border),
            Expanded(
              child: tampil.isEmpty
                  ? const Center(
                      child: Text(
                        'Head/Atasan Divisi tidak ditemukan.',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      itemCount: tampil.length,
                      itemBuilder: (BuildContext context, int index) {
                        final _TargetOption target = tampil[index];
                        final bool selected = target.id == widget.selectedId;
                        return ListTile(
                          leading: CircleAvatar(
                            backgroundColor:
                                AppColors.primary.withValues(alpha: 0.10),
                            child: Text(
                              target.name.trim().isEmpty
                                  ? 'K'
                                  : target.name
                                      .trim()
                                      .substring(0, 1)
                                      .toUpperCase(),
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                          title: Text(
                            target.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight:
                                  selected ? FontWeight.w800 : FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          subtitle: target.jabatan.trim().isEmpty
                              ? null
                              : Text(
                                  target.jabatan,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                          trailing: selected
                              ? const Icon(
                                  Icons.check_circle_rounded,
                                  color: AppColors.primary,
                                  size: 20,
                                )
                              : null,
                          onTap: () => Navigator.of(context).pop(target),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}