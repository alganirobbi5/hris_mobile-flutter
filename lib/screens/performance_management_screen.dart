import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import '../config/api_config.dart';
import '../services/app_session.dart';
import '../services/employee_request.dart';
import '../services/leave_leader_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_toast.dart';
import '../widgets/glass_app_bar.dart';
import '../widgets/section_card.dart';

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
  bool _canReview = false;
  int? _employeeId;
  int _tab = 0;
  String _statusFilter = 'all';
  List<Map<String, dynamic>> _myList = <Map<String, dynamic>>[];
  List<Map<String, dynamic>> _reviewList = <Map<String, dynamic>>[];

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final String? role = await AppSession.resolveRole();
    await AppSession.resolveIsLeaveLeader();
    if (!mounted) return;
    setState(() {
      _isHr = AppSession.isHrRole(role);
      _canReview = AppSession.isLeader;
    });
    _employeeId = await AppSession.currentEmployeeId();
    await _loadData();
  }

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

  Future<void> _openFile(String raw) async {
    final String url = raw.trim();
    if (url.isEmpty) {
      AppToast.warning('File tidak tersedia');
      return;
    }
    final Uri uri = url.startsWith('http')
        ? Uri.parse(url)
        : ApiConfig.uri(url.startsWith('/') ? url.substring(1) : url);
    try {
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        AppToast.error('Gagal membuka file');
      }
    } catch (_) {
      AppToast.error('Gagal membuka file');
    }
  }

  Future<void> _openAjukan() async {
    if (_employeeId == null || _employeeId! <= 0) {
      AppToast.warning('Employee id tidak ditemukan. Login ulang.');
      return;
    }
    List<LeaveLeader> leaders = <LeaveLeader>[];
    try {
      final LeaveLeadersResult result = await LeaveLeaderService.fetch();
      leaders = result.leaders;
    } catch (_) {}
    if (!mounted) return;
    if (leaders.isEmpty) {
      AppToast.warning('Belum ada atasan (SLT) tersedia');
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
        leaders: leaders,
      ),
    );
    if (saved == true) {
      await _loadData();
      AppToast.success('Pengajuan performance terkirim');
    }
  }

  Future<void> _openResubmit(Map<String, dynamic> item) async {
    final int id = int.tryParse('${item['id']}') ?? 0;
    if (id <= 0) return;
    final List<PlatformFile> files = await _pickFiles();
    if (files.isEmpty) return;
    try {
      final String? token = await AppSession.resolveToken();
      final http.MultipartRequest request =
          http.MultipartRequest('POST', ApiConfig.uri('performance_management.php'))
            ..headers.addAll(ApiConfig.authHeaders(token));
      final Map<String, dynamic> body =
          EmployeeRequest.performanceResubmitBody(id: id, attachmentName: files.map((PlatformFile f) => f.name).join(', '));
      body.forEach((String k, dynamic v) => request.fields[k] = v.toString());
      for (final PlatformFile file in files) {
        await EmployeeRequest.attachPlatformFile(
          request,
          file,
          fieldNames: const <String>['file[]', 'file', 'attachment[]', 'attachment'],
        );
      }
      final http.StreamedResponse resp = await request.send().timeout(const Duration(seconds: 40));
      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        AppToast.success('Revisi berhasil dikirim');
        await _loadData();
      } else {
        AppToast.error('Gagal mengirim revisi (HTTP ${resp.statusCode})');
      }
    } catch (_) {
      AppToast.error('Gagal terhubung ke server');
    }
  }

  Future<List<PlatformFile>> _pickFiles() async {
    try {
      final FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowMultiple: true,
        allowedExtensions: const <String>['pdf', 'jpg', 'jpeg', 'png', 'doc', 'docx'],
        withData: true,
      );
      if (result != null && result.files.isNotEmpty) return result.files;
    } catch (_) {
      AppToast.error('Gagal memilih file');
    }
    return const <PlatformFile>[];
  }

  Future<void> _openComment(Map<String, dynamic> item) async {
    final int id = int.tryParse('${item['id']}') ?? 0;
    if (id <= 0) return;
    final TextEditingController controller = TextEditingController();
    final String? text = await showDialog<String>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Beri Komentar'),
        content: TextField(
          controller: controller,
          maxLines: 4,
          decoration: const InputDecoration(labelText: 'Komentar SLT'),
        ),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Kirim'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (text == null || text.isEmpty) return;
    final bool ok = await _postJson(
      EmployeeRequest.performanceCommentBody(id: id, komentar: text),
      'Komentar terkirim',
    );
    if (ok) await _loadData();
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const GlassAppBar(title: Text('Performance Management')),
      floatingActionButton: !_isHr
          ? FloatingActionButton.extended(
              onPressed: _openAjukan,
              icon: const Icon(Icons.add),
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
              label: const Text('Perlu Review SLT'),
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
        child: Text('Belum ada pengajuan untuk status yang dipilih.'),
      );
    }
    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView.builder(
        padding: const EdgeInsets.only(top: 6, bottom: 96),
        itemCount: list.length,
        itemBuilder: (BuildContext context, int index) {
          final Map<String, dynamic> item = list[index];
          final String status = (item['status'] ?? 'submitted').toString();
          final bool ownerView = _tab == 0 && !_isHr;
          return _PerformanceCard(
            item: item,
            ownerView: ownerView,
            canReview: _canReview && _truthy(item['can_review']),
            onOpenFile: _openFile,
            onResubmit: _needsRevision(status) ? () => _openResubmit(item) : null,
            onComment: () => _openComment(item),
            onReview: () => _openReview(item),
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
  });

  final Map<String, dynamic> item;
  final bool ownerView;
  final bool canReview;
  final Future<void> Function(String) onOpenFile;
  final VoidCallback? onResubmit;
  final VoidCallback onComment;
  final VoidCallback onReview;

  @override
  Widget build(BuildContext context) {
    final String status = (item['status'] ?? 'submitted').toString();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: SectionCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            _buildHeader(status),
            const SizedBox(height: 8),
            _buildInfo(),
            _buildFileButton(),
            _buildComments(),
            _buildActions(status),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(String status) {
    final String title = _pick(item, <String>['judul', 'title']);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(
          child: Text(
            title.isEmpty ? 'Performance' : title,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: _perfColor(status),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            _perfLabel(status),
            style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }

  Widget _buildInfo() {
    final String atasan = _pick(item, <String>['atasan_tujuan', 'atasan', 'slt_name', 'reviewer_name', 'nama_atasan']);
    final String periode = _pick(item, <String>['periode', 'period']);
    final String deskripsi = _pick(item, <String>['deskripsi', 'description']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (atasan.isNotEmpty)
          Text('Atasan: $atasan',
              style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
        if (periode.isNotEmpty)
          Text('Periode: $periode',
              style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
        if (deskripsi.isNotEmpty) ...<Widget>[
          const SizedBox(height: 4),
          Text(deskripsi, style: const TextStyle(fontSize: 12)),
        ],
      ],
    );
  }

  Widget _buildFileButton() {
    final String fileUrl = _pick(item, <String>['file_url', 'attachment', 'url', 'file', 'path', 'lampiran']);
    if (fileUrl.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: OutlinedButton.icon(
        onPressed: () => onOpenFile(fileUrl),
        icon: const Icon(Icons.attach_file, size: 16),
        label: const Text('Buka Lampiran File'),
      ),
    );
  }

  Widget _buildComments() {
    final List<Map<String, dynamic>> comments = _asComments(item['comments']);
    if (comments.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text('Komentar SLT',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          for (final Map<String, dynamic> c in comments) _commentTile(c),
        ],
      ),
    );
  }

  Widget _commentTile(Map<String, dynamic> c) {
    final String name = _pick(c, <String>['nama', 'nama_lengkap', 'user_name', 'name', 'slt_name']);
    final String time = _pick(c, <String>['waktu', 'created_at', 'tanggal', 'time']);
    final String text = _pick(c, <String>['komentar', 'comment', 'isi', 'catatan', 'message']);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.field,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            <String>[name, time].where((String s) => s.isNotEmpty).join(' • '),
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 2),
          Text(text, style: const TextStyle(fontSize: 12)),
        ],
      ),
    );
  }

  Widget _buildActions(String status) {
    final List<Widget> buttons = <Widget>[];
    if (ownerView && onResubmit != null) {
      buttons.add(FilledButton.icon(
        onPressed: onResubmit,
        icon: const Icon(Icons.upload_file, size: 16),
        label: const Text('Upload Ulang / Revisi File'),
      ));
    }
    if (canReview) {
      buttons.add(OutlinedButton.icon(
        onPressed: onComment,
        icon: const Icon(Icons.chat_bubble_outline, size: 16),
        label: const Text('Beri Komentar'),
      ));
      buttons.add(FilledButton.icon(
        onPressed: onReview,
        icon: const Icon(Icons.rate_review_outlined, size: 16),
        label: const Text('Review / Ubah Status'),
      ));
    }
    if (buttons.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Wrap(spacing: 8, runSpacing: 8, children: buttons),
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
    _status = _perfStatusApis.contains(key) ? key : 'on_reviewed';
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
    return AlertDialog(
      title: const Text('Ubah Status'),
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
                for (int i = 0; i < _perfStatusApis.length; i++)
                  DropdownMenuItem<String>(
                    value: _perfStatusApis[i],
                    child: Text(_perfStatusLabels[i]),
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
              decoration: const InputDecoration(labelText: 'Catatan / Komentar SLT'),
            ),
            if (widget.fileUrl.isNotEmpty) ...<Widget>[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => widget.onOpen(widget.fileUrl),
                icon: const Icon(Icons.attach_file, size: 16),
                label: const Text('Buka Lampiran File'),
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
  const _PerformanceFormSheet({required this.employeeId, required this.leaders});

  final int employeeId;
  final List<LeaveLeader> leaders;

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
    _atasanId = widget.leaders.first.userId;
  }

  @override
  void dispose() {
    _periode.dispose();
    _judul.dispose();
    _deskripsi.dispose();
    super.dispose();
  }

  Future<void> _pickFiles() async {
    try {
      final FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowMultiple: true,
        allowedExtensions: const <String>['pdf', 'jpg', 'jpeg', 'png', 'doc', 'docx'],
        withData: true,
      );
      if (result != null && result.files.isNotEmpty) {
        setState(() => _files = <PlatformFile>[..._files, ...result.files]);
      }
    } catch (_) {
      AppToast.error('Gagal memilih file');
    }
  }

  Future<void> _submit() async {
    if (_judul.text.trim().isEmpty) {
      AppToast.warning('Judul laporan wajib diisi');
      return;
    }
    if (_files.isEmpty) {
      AppToast.warning('Silakan lampirkan file kinerja');
      return;
    }
    setState(() => _sending = true);
    try {
      final String? token = await AppSession.resolveToken();
      final http.MultipartRequest request =
          http.MultipartRequest('POST', ApiConfig.uri('performance_management.php'))
            ..headers.addAll(ApiConfig.authHeaders(token));
      final Map<String, dynamic> body = EmployeeRequest.performanceCreateBody(
        employeeId: widget.employeeId,
        atasanTujuanId: _atasanId,
        periode: _periode.text.trim(),
        judul: _judul.text.trim(),
        deskripsi: _deskripsi.text.trim(),
        attachmentName: _files.map((PlatformFile f) => f.name).join(', '),
      );
      body.forEach((String k, dynamic v) => request.fields[k] = v.toString());
      for (final PlatformFile file in _files) {
        await EmployeeRequest.attachPlatformFile(
          request,
          file,
          fieldNames: const <String>['file[]', 'file', 'attachment[]', 'attachment'],
        );
      }
      final http.StreamedResponse response =
          await request.send().timeout(const Duration(seconds: 40));
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (mounted) Navigator.pop(context, true);
      } else {
        AppToast.error('Gagal mengirim pengajuan (HTTP ${response.statusCode})');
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
    return DropdownButtonFormField<int>(
      initialValue: _atasanId,
      isExpanded: true,
      decoration: _dec('SLT Pemberi Persetujuan'),
      items: widget.leaders
          .map((LeaveLeader l) => DropdownMenuItem<int>(
                value: l.userId,
                child: Text(l.displayName, overflow: TextOverflow.ellipsis),
              ))
          .toList(),
      onChanged: (int? v) => setState(() => _atasanId = v ?? _atasanId),
    );
  }

  Widget _buildFileField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (_files.isNotEmpty)
          for (int i = 0; i < _files.length; i++)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.field,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: <Widget>[
                  const Icon(Icons.description_outlined, size: 18, color: AppColors.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(_files[i].name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12)),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 16, color: AppColors.danger),
                    onPressed: () => setState(() => _files.removeAt(i)),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                  ),
                ],
              ),
            ),
        OutlinedButton.icon(
          onPressed: _pickFiles,
          icon: const Icon(Icons.attach_file),
          label: Text(_files.isEmpty ? 'Lampirkan File Kinerja' : 'Tambah File Lain'),
        ),
      ],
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
