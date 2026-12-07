import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

import '../config/api_config.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/lampiran_pengumuman.dart';
import '../services/app_session.dart';
import '../services/employee_request.dart';
import '../services/karyawan_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_toast.dart';
import '../widgets/glass_app_bar.dart';
import '../widgets/lampiran_preview.dart';
import 'riwayat_detail_screen.dart';

const List<String> _bulanNama = <String>[
  'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
  'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
];

class PaySlipScreen extends StatefulWidget {
  const PaySlipScreen({super.key});

  @override
  State<PaySlipScreen> createState() => _PaySlipScreenState();
}

class _PaySlipScreenState extends State<PaySlipScreen> {
  bool _isLoading = true;
  String? _error;
  bool _isHr = false;
  int? _employeeId;
  int? _filterEmployeeId;
  int _selectedTahun = DateTime.now().year;
  late List<int> _tahunList;
  List<KaryawanItem> _employees = <KaryawanItem>[];
  List<Map<String, dynamic>> _slips = <Map<String, dynamic>>[];
  final Set<int> _readIds = <int>{};

  String get _readStorageKey {
    final int uid = _employeeId ?? 0;
    return 'pay_slip_read_ids_${uid}_$_selectedTahun';
  }

  Future<void> _loadReadIds() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final List<String> raw = prefs.getStringList(_readStorageKey) ?? const <String>[];
      if (!mounted) return;
      setState(() {
        _readIds
          ..clear()
          ..addAll(raw.map((String e) => int.tryParse(e) ?? 0).where((int e) => e > 0));
      });
    } catch (_) {}
  }

  Future<void> _saveReadIds() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(
        _readStorageKey,
        _readIds.map((int e) => e.toString()).toList(),
      );
    } catch (_) {}
  }

  Future<void> _markRead(int id) async {
    if (id <= 0 || _isHr || _readIds.contains(id)) return;
    setState(() => _readIds.add(id));
    await _saveReadIds();
  }

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    _buildTahun();
    final String? role = await AppSession.resolveRole();
    _employeeId = await AppSession.currentEmployeeId();
    if (!mounted) return;
    setState(() => _isHr = AppSession.isHrRole(role));
    if (_isHr) unawaited(_loadEmployees());
    await _loadReadIds();
    await _fetch();
  }

  void _buildTahun() {
    final int now = DateTime.now().year;
    _tahunList = <int>[for (int y = now - 3; y <= now + 1; y++) y];
    if (!_tahunList.contains(_selectedTahun)) _selectedTahun = now;
  }

  Future<void> _loadEmployees() async {
    try {
      final List<KaryawanItem> items = await KaryawanService.fetchAll();
      if (!mounted) return;
      setState(() => _employees = items);
    } catch (_) {}
  }

  Future<void> _fetch() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final int? targetId = _isHr ? _filterEmployeeId : _employeeId;
      final Uri uri = EmployeeRequest.paySlipsUri(
        employeeId: targetId,
        tahun: _selectedTahun,
      );
      final String? token = await AppSession.resolveToken();
      final http.Response resp = await http
          .get(uri, headers: ApiConfig.authHeaders(token))
          .timeout(const Duration(seconds: 20));
      if (!mounted) return;
      if (resp.statusCode != 200) {
        setState(() {
          _error = 'Gagal memuat slip gaji (HTTP ${resp.statusCode})';
          _isLoading = false;
        });
        return;
      }
      final List<Map<String, dynamic>> items = _parseList(resp.body);
      setState(() {
        _slips = items;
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
            decoded['slips'] ??
            decoded['result'] ??
            decoded['items'];
      }
      if (raw is List) {
        return raw.whereType<Map<String, dynamic>>().toList();
      }
    } catch (_) {}
    return <Map<String, dynamic>>[];
  }

  String _pick(Map<String, dynamic> map, List<String> keys) {
    for (final String k in keys) {
      final String v = (map[k] ?? '').toString().trim();
      if (v.isNotEmpty) return v;
    }
    return '';
  }

  String _periodLabel(Map<String, dynamic> slip) {
    final String bulanRaw = _pick(slip, <String>['bulan', 'month']);
    final String tahun = _pick(slip, <String>['tahun', 'year']);
    final int? bulanNum = int.tryParse(bulanRaw);
    final String bulan = (bulanNum != null && bulanNum >= 1 && bulanNum <= 12)
        ? _bulanNama[bulanNum - 1]
        : bulanRaw;
    return <String>[bulan, tahun].where((String s) => s.isNotEmpty).join(' ');
  }

  String _formatDate(dynamic dt) {
    final String raw = (dt ?? '').toString().trim();
    if (raw.isEmpty) return '-';
    final DateTime? parsed = DateTime.tryParse(raw);
    if (parsed != null) return DateFormat('dd MMM yyyy').format(parsed);
    return raw;
  }

  Future<void> _openFile(String raw) async {
    final String value = raw.trim();
    if (value.isEmpty || !mounted) return;
    await LampiranViewer.buka(context, sumber: value);
  }

  Future<void> _openForm({Map<String, dynamic>? slip}) async {
    if (_employees.isEmpty) await _loadEmployees();
    if (!mounted) return;
    final bool? saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext ctx) => _PaySlipFormSheet(
        isHr: _isHr,
        employees: _employees,
        tahunList: _tahunList,
        slip: slip,
      ),
    );
    if (saved == true) {
      await _fetch();
      AppToast.success(slip == null ? 'Slip gaji diunggah' : 'Slip gaji diperbarui');
    }
  }

  Future<void> _deleteSlip(Map<String, dynamic> slip) async {
    final int id = int.tryParse((slip['id'] ?? '').toString()) ?? 0;
    if (id <= 0) return;
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Hapus Slip Gaji'),
        content: const Text('Yakin ingin menghapus slip gaji ini?'),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Hapus')),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      final String? token = await AppSession.resolveToken();
      final http.Response res = await http
          .post(
            ApiConfig.uri('pay_slips.php'),
            headers: ApiConfig.authHeaders(token),
            body: jsonEncode(EmployeeRequest.paySlipDeleteBody(id: id)),
          )
          .timeout(const Duration(seconds: 20));
      if (res.statusCode >= 200 && res.statusCode < 300) {
        AppToast.success('Slip gaji dihapus');
        await _fetch();
      } else {
        AppToast.error('Gagal menghapus slip (HTTP ${res.statusCode})');
      }
    } catch (_) {
      AppToast.error('Gagal terhubung ke server');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: GlassAppBar(
        title: Text(_isHr ? 'Pay Slip - HR' : 'Pay Slip Saya'),
      ),
      floatingActionButton: _isHr
          ? FloatingActionButton.extended(
              onPressed: () => _openForm(),
              icon: const Icon(Icons.add),
              label: const Text('Tambah Pay Slip'),
            )
          : null,
      body: SafeArea(
        top: false,
        child: Column(
          children: <Widget>[
            _buildFilter(),
            Expanded(child: _buildBody()),
          ],
        ),
      ),
    );
  }

  Widget _buildFilter() {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: DropdownButtonFormField<int>(
                  initialValue: _selectedTahun,
                  decoration: const InputDecoration(labelText: 'Tahun'),
                  items: _tahunList
                      .map((int y) => DropdownMenuItem<int>(
                            value: y,
                            child: Text(y.toString()),
                          ))
                      .toList(),
                  onChanged: (int? v) async {
                    if (v == null) return;
                    setState(() => _selectedTahun = v);
                    await _loadReadIds();
                    await _fetch();
                  },
                ),
              ),
            ],
          ),
          if (_isHr) ...<Widget>[
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              initialValue: _filterEmployeeId ?? 0,
              decoration: const InputDecoration(labelText: 'Filter Karyawan'),
              items: <DropdownMenuItem<int>>[
                const DropdownMenuItem<int>(value: 0, child: Text('Semua Karyawan')),
                ..._employees.map((KaryawanItem e) => DropdownMenuItem<int>(
                      value: e.id,
                      child: Text(e.namaLengkap),
                    )),
              ],
              onChanged: (int? v) async {
                setState(() => _filterEmployeeId = (v == null || v == 0) ? null : v);
                await _loadReadIds();
                await _fetch();
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_error != null) return Center(child: Text(_error!));
    if (_slips.isEmpty) {
      if (_isLoading) return const Center(child: CircularProgressIndicator());
      return const Center(child: Text('Belum ada slip gaji.'));
    }
    return Stack(
      children: <Widget>[
        RefreshIndicator(
          onRefresh: _fetch,
          child: ListView.builder(
            padding: const EdgeInsets.only(bottom: 24),
            itemCount: _slips.length,
            itemBuilder: (BuildContext context, int index) {
              final Map<String, dynamic> slip = _slips[index];
              final int slipId = int.tryParse((slip['id'] ?? '').toString()) ?? 0;
              return _SlipCard(
                slip: slip,
                isHr: _isHr,
                periodLabel: _periodLabel(slip),
                employeeName: _pick(slip, <String>['employee_name', 'nama_lengkap', 'nama', 'name']),
                uploadDate: _formatDate(slip['tanggal_unggah'] ?? slip['created_at'] ?? slip['tanggal']),
                catatan: _pick(slip, <String>['catatan', 'catatan_hr', 'deskripsi', 'judul']),
                fileUrl: _pick(slip, <String>['file_url', 'attachment', 'url', 'file', 'path', 'dokumen']),
                onOpen: _openFile,
                isReadStatus: slipId > 0 && _readIds.contains(slipId),
                onMarkRead: _markRead,
                onEdit: _isHr ? () => _openForm(slip: slip) : null,
                onDelete: _isHr ? () => _deleteSlip(slip) : null,
              );
            },
          ),
        ),
        if (_isLoading)
          const Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: LinearProgressIndicator(minHeight: 2),
          ),
      ],
    );
  }
}

class _SlipCard extends StatelessWidget {
  const _SlipCard({
    required this.slip,
    required this.isHr,
    required this.periodLabel,
    required this.employeeName,
    required this.uploadDate,
    required this.catatan,
    required this.fileUrl,
    required this.onOpen,
    required this.isReadStatus,
    this.onMarkRead,
    this.onEdit,
    this.onDelete,
  });

  final Map<String, dynamic> slip;
  final bool isHr;
  final String periodLabel;
  final String employeeName;
  final String uploadDate;
  final String catatan;
  final String fileUrl;
  final Future<void> Function(String) onOpen;
  final bool isReadStatus;
  final ValueChanged<int>? onMarkRead;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  RiwayatDetailScreen _buildDetail(BuildContext context, {required bool readNow}) {
    final String title = isHr && employeeName.isNotEmpty ? employeeName : 'Pay Slip';
    final dynamic attachmentsRaw = slip['attachments'];
    final List<LampiranPengumuman> lampiran =
        LampiranPengumuman.listFromJsonValue(attachmentsRaw);
    final String tgl = uploadDate.isEmpty ? periodLabel : uploadDate;
    final bool read = isReadStatus || readNow;
    return RiwayatDetailScreen(
      title: title,
      category: 'Pay Slip',
      dateLabel: tgl,
      pipelineStyle: true,
      statusLabel: read ? 'Dilihat' : 'Menunggu',
      statusColor: read ? AppColors.success : AppColors.pending,
      showStatusBadge: false,
      author: 'From HR',
      authorIcon: Icons.badge_outlined,
      description: catatan,
      items: const <RiwayatDetailItem>[],
      processStatus: read ? 'Dilihat' : 'Menunggu',
      processSubmissionTime: tgl,
      processStep1Title: 'Pemberitahuan',
      processStep2Title: 'Menunggu',
      processSubmissionSubtitle: 'Dikirim dari HR untuk Anda',
      processPendingSubtitle: 'Menunggu',
      processApprovedSubtitle: 'Telah dilihat dan disetujui',
      processLeaderName: 'HR',
      processApproverName: 'HR',
      processReplyTitle: 'BALASAN HR',
      processReplyActor: 'HR',
      showApplicantReason: false,
      attachment: lampiran.isEmpty
          ? null
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                for (int i = 0; i < lampiran.length; i++) ...<Widget>[
                  LampiranPreview(
                    lampiran: lampiran[i],
                    height: 180,
                    allowPlayback: true,
                    allowOpen: true,
                    showDownload: isHr,
                    showShare: true,
                  ),
                  if (i < lampiran.length - 1) const SizedBox(height: 12),
                ],
              ],
            ),
      actions: <Widget>[
        if (onEdit != null)
          OutlinedButton.icon(
            onPressed: () {
              Navigator.pop(context);
              onEdit!();
            },
            icon: const Icon(Icons.edit_outlined, size: 16),
            label: const Text('Edit'),
          ),
        if (onDelete != null)
          OutlinedButton.icon(
            onPressed: () {
              Navigator.pop(context);
              onDelete!();
            },
            icon: const Icon(Icons.delete_outline, size: 16),
            label: const Text('Hapus'),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final String title = isHr && employeeName.isNotEmpty ? employeeName : 'Pay Slip';
    final String subtitle = catatan.isNotEmpty ? catatan : 'Periode $periodLabel';
    final int slipId = int.tryParse((slip['id'] ?? '').toString()) ?? 0;
    final bool isRead = isReadStatus;
    final String statusLabel = isRead ? 'Dilihat' : 'Menunggu';
    final Color statusColor = isRead ? AppColors.success : AppColors.pending;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: _PaySlipEnvelopeCard(
        title: title,
        subtitle: subtitle,
        dateLabel: uploadDate.isEmpty ? periodLabel : uploadDate,
        statusLabel: statusLabel,
        statusColor: statusColor,
        onTap: () {
          if (!isHr) onMarkRead?.call(slipId);
          Navigator.push(context, MaterialPageRoute<void>(builder: (_) => _buildDetail(context, readNow: !isHr)));
        },
        trailing: isHr ? Row(mainAxisSize: MainAxisSize.min, children: <Widget>[
          if (onEdit != null) IconButton(padding: EdgeInsets.zero, visualDensity: VisualDensity.compact, icon: const Icon(Icons.edit_outlined, size: 17, color: AppColors.textSecondary), onPressed: onEdit),
          if (onDelete != null) IconButton(padding: EdgeInsets.zero, visualDensity: VisualDensity.compact, icon: const Icon(Icons.delete_outline, size: 17, color: AppColors.textSecondary), onPressed: onDelete),
        ]) : null,
      ),
    );
  }
}

class _PaySlipFormSheet extends StatefulWidget {
  const _PaySlipFormSheet({
    required this.isHr,
    required this.employees,
    required this.tahunList,
    this.slip,
  });

  final bool isHr;
  final List<KaryawanItem> employees;
  final List<int> tahunList;
  final Map<String, dynamic>? slip;

  @override
  State<_PaySlipFormSheet> createState() => _PaySlipFormSheetState();
}

class _PaySlipFormSheetState extends State<_PaySlipFormSheet> {
  late final TextEditingController _judul;
  late final TextEditingController _catatan;
  int? _employeeId;
  int _bulan = DateTime.now().month;
  late int _tahun;
  List<PlatformFile> _files = <PlatformFile>[];
  bool _sending = false;

  bool get _isEdit => widget.slip != null;

  @override
  void initState() {
    super.initState();
    final Map<String, dynamic>? s = widget.slip;
    _judul = TextEditingController(text: (s?['judul'] ?? '').toString());
    _catatan = TextEditingController(text: (s?['catatan'] ?? s?['deskripsi'] ?? '').toString());
    final int bulanParsed = int.tryParse((s?['bulan'] ?? '').toString()) ?? DateTime.now().month;
    _bulan = (bulanParsed >= 1 && bulanParsed <= 12) ? bulanParsed : DateTime.now().month;
    _tahun = int.tryParse((s?['tahun'] ?? '').toString()) ?? DateTime.now().year;
    if (_tahun < 2000 || _tahun > DateTime.now().year + 1) _tahun = DateTime.now().year;
    final int empParsed = int.tryParse((s?['employee_id'] ?? '').toString()) ?? 0;
    _employeeId = empParsed > 0
        ? empParsed
        : (widget.employees.isNotEmpty ? widget.employees.first.id : null);
  }

  @override
  void dispose() {
    _judul.dispose();
    _catatan.dispose();
    super.dispose();
  }

  bool _isAllowedPayslipImage(PlatformFile file) {
    final String ext = file.name.contains('.')
        ? file.name.split('.').last.toLowerCase()
        : '';
    const Set<String> allowedExt = <String>{'jpg', 'jpeg', 'png'};
    if (!allowedExt.contains(ext)) return false;
    final Uint8List? bytes = file.bytes;
    if (bytes != null && bytes.length >= 4) {
      final bool isJpeg = bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF;
      final bool isPng = bytes.length >= 8 &&
          bytes[0] == 0x89 && bytes[1] == 0x50 && bytes[2] == 0x4E && bytes[3] == 0x47 &&
          bytes[4] == 0x0D && bytes[5] == 0x0A && bytes[6] == 0x1A && bytes[7] == 0x0A;
      return isJpeg || isPng;
    }
    return true;
  }

  Future<void> _submit() async {
    if (_judul.text.trim().isEmpty) {
      AppToast.warning('Judul wajib diisi');
      return;
    }
    if (!_isEdit && _files.isEmpty) {
      AppToast.warning('Silakan lampirkan file slip gaji');
      return;
    }
    for (final PlatformFile file in _files) {
      if (!_isAllowedPayslipImage(file)) {
        AppToast.error('Format file tidak didukung. Silakan unggah file JPG, JPEG, atau PNG.');
        return;
      }
    }
    if (_employeeId == null || _employeeId! <= 0) {
      AppToast.warning('Pilih karyawan terlebih dahulu');
      return;
    }
    setState(() => _sending = true);
    try {
      final String? token = await AppSession.resolveToken();
      final http.MultipartRequest request =
          http.MultipartRequest('POST', ApiConfig.uri('pay_slips.php'))
            ..headers.addAll(ApiConfig.authHeadersMultipart(token));
      final Map<String, dynamic> body = _isEdit
          ? EmployeeRequest.paySlipUpdateBody(
              id: int.tryParse('${widget.slip!['id']}') ?? 0,
              judul: _judul.text.trim(),
              bulan: '$_bulan',
              tahun: '$_tahun',
              catatan: _catatan.text.trim(),
            )
          : EmployeeRequest.paySlipCreateBody(
              employeeId: _employeeId!,
              judul: _judul.text.trim(),
              bulan: '$_bulan',
              tahun: '$_tahun',
              catatan: _catatan.text.trim(),
            );
      body.forEach((String k, dynamic v) => request.fields[k] = v.toString());
      if (_files.isNotEmpty) {
        request.fields['attachment_name'] =
            _files.map((PlatformFile f) => f.name).join(', ');
      }
      for (final PlatformFile file in _files) {
        await EmployeeRequest.attachPlatformFile(
          request,
          file,
          fieldNames: const <String>['file[]'],
        );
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
            'Gagal menyimpan slip (HTTP ${response.statusCode})',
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
            Text(
              _isEdit ? 'Edit Pay Slip' : 'Unggah Pay Slip',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 16),
            if (!_isEdit) _buildEmployeeField(),
            if (!_isEdit) const SizedBox(height: 12),
            _buildPeriodeFields(),
            const SizedBox(height: 12),
            TextField(controller: _judul, decoration: _dec('Judul')),
            const SizedBox(height: 12),
            TextField(
              controller: _catatan,
              maxLines: 3,
              decoration: _dec('Catatan'),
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

  Widget _buildEmployeeField() {
    return DropdownButtonFormField<int>(
      initialValue: _employeeId,
      isExpanded: true,
      decoration: _dec('Karyawan'),
      items: widget.employees
          .map((KaryawanItem e) => DropdownMenuItem<int>(
                value: e.id,
                child: Text(e.namaLengkap, overflow: TextOverflow.ellipsis),
              ))
          .toList(),
      onChanged: (int? v) => setState(() => _employeeId = v),
    );
  }

  Widget _buildPeriodeFields() {
    return Row(
      children: <Widget>[
        Expanded(
          child: DropdownButtonFormField<int>(
            initialValue: _bulan,
            decoration: _dec('Bulan'),
            items: <DropdownMenuItem<int>>[
              for (int m = 1; m <= 12; m++)
                DropdownMenuItem<int>(value: m, child: Text(_bulanNama[m - 1])),
            ],
            onChanged: (int? v) => setState(() => _bulan = v ?? _bulan),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: DropdownButtonFormField<int>(
            initialValue: _tahun,
            decoration: _dec('Tahun'),
            items: widget.tahunList
                .map((int y) => DropdownMenuItem<int>(value: y, child: Text('$y')))
                .toList(),
            onChanged: (int? v) => setState(() => _tahun = v ?? _tahun),
          ),
        ),
      ],
    );
  }

  Widget _buildFileField() {
    return LampiranPicker(
      label: 'Lampiran Slip Gaji (opsional)',
      hint: 'Hanya JPG, JPEG, atau PNG. Bisa tambah lebih dari satu file.',
      allowedExtensions: const <String>['jpg', 'jpeg', 'png'],
      invalidMessage:
          'Format file tidak didukung. Silakan unggah file JPG, JPEG, atau PNG.',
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
                : const Text('Simpan'),
          ),
        ),
      ],
    );
  }
}

class _PaySlipEnvelopeCard extends StatelessWidget {
  const _PaySlipEnvelopeCard({
    required this.title,
    required this.subtitle,
    required this.dateLabel,
    required this.statusLabel,
    required this.statusColor,
    required this.onTap,
    this.trailing,
  });

  final String title;
  final String subtitle;
  final String dateLabel;
  final String statusLabel;
  final Color statusColor;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Ink(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: statusColor.withValues(alpha: 0.16)),
            boxShadow: const <BoxShadow>[
              BoxShadow(
                color: Color(0x0C0F172A),
                blurRadius: 14,
                offset: Offset(0, 6),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Column(
              children: <Widget>[
                SizedBox(
                  height: 38,
                  child: Stack(
                    children: <Widget>[
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _PaySlipFlapPainter(color: statusColor),
                        ),
                      ),
                      Positioned(
                        left: 14,
                        top: 10,
                        child: Row(
                          children: <Widget>[
                            Icon(
                              Icons.mark_email_unread_outlined,
                              size: 13,
                              color: statusColor,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'PAY SLIP',
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.4,
                                color: statusColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Positioned(
                        right: 12,
                        top: 4,
                        child: Text('💰', style: TextStyle(fontSize: 18)),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
                  child: Row(
                    children: <Widget>[
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: statusColor.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: Icon(
                          Icons.payments_outlined,
                          size: 21,
                          color: statusColor,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: <Widget>[
                                const Icon(
                                  Icons.calendar_today_outlined,
                                  size: 11,
                                  color: AppColors.textSecondary,
                                ),
                                const SizedBox(width: 5),
                                Expanded(
                                  child: Text(
                                    dateLabel,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: statusColor.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    statusLabel,
                                    style: TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w800,
                                      color: statusColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      trailing ??
                          const Icon(
                            Icons.chevron_right_rounded,
                            size: 20,
                            color: AppColors.textSecondary,
                          ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PaySlipFlapPainter extends CustomPainter {
  const _PaySlipFlapPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final Path flap = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width / 2, 24)
      ..lineTo(size.width, 0)
      ..close();
    canvas.drawPath(flap, Paint()..color = color.withValues(alpha: 0.07));
    final Paint line = Paint()
      ..color = color.withValues(alpha: 0.22)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;
    canvas.drawLine(Offset.zero, Offset(size.width / 2, 24), line);
    canvas.drawLine(Offset(size.width, 0), Offset(size.width / 2, 24), line);
  }

  @override
  bool shouldRepaint(_PaySlipFlapPainter oldDelegate) =>
      oldDelegate.color != color;
}
