import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/api_config.dart';
import '../services/app_session.dart';
import '../services/employee_request.dart';
import '../services/karyawan_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_toast.dart';
import '../widgets/glass_app_bar.dart';
import '../widgets/riwayat_news_card.dart';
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

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final String? role = await AppSession.resolveRole();
    _isHr = AppSession.isHrRole(role);
    _employeeId = await AppSession.currentEmployeeId();
    _buildTahun();
    if (_isHr) await _loadEmployees();
    if (!mounted) return;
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
    if (value.isEmpty) return;
    Uri? uri = Uri.tryParse(value);
    if (uri == null || !uri.hasScheme) {
      uri = Uri.tryParse(ApiConfig.secureWebUrl(value));
    }
    if (uri == null) {
      if (!mounted) return;
      AppToast.error('File slip gaji tidak valid.');
      return;
    }
    try {
      final bool ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok && mounted) AppToast.error('Gagal membuka file slip gaji.');
    } catch (_) {
      if (mounted) AppToast.error('Gagal membuka file slip gaji.');
    }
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
                  onChanged: (int? v) {
                    if (v == null) return;
                    setState(() => _selectedTahun = v);
                    _fetch();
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
              onChanged: (int? v) {
                setState(() => _filterEmployeeId = (v == null || v == 0) ? null : v);
                _fetch();
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return Center(child: Text(_error!));
    if (_slips.isEmpty) {
      return const Center(child: Text('Belum ada slip gaji.'));
    }
    return RefreshIndicator(
      onRefresh: _fetch,
      child: ListView.builder(
        padding: const EdgeInsets.only(bottom: 24),
        itemCount: _slips.length,
        itemBuilder: (BuildContext context, int index) {
          final Map<String, dynamic> slip = _slips[index];
          return _SlipCard(
            slip: slip,
            isHr: _isHr,
            periodLabel: _periodLabel(slip),
            employeeName: _pick(slip, <String>['employee_name', 'nama_lengkap', 'nama', 'name']),
            uploadDate: _formatDate(slip['tanggal_unggah'] ?? slip['created_at'] ?? slip['tanggal']),
            catatan: _pick(slip, <String>['catatan', 'catatan_hr', 'deskripsi', 'judul']),
            fileUrl: _pick(slip, <String>['file_url', 'attachment', 'url', 'file', 'path', 'dokumen']),
            onOpen: _openFile,
            onEdit: _isHr ? () => _openForm(slip: slip) : null,
            onDelete: _isHr ? () => _deleteSlip(slip) : null,
          );
        },
      ),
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
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final String title = isHr && employeeName.isNotEmpty ? employeeName : 'Pay Slip';
    final String subtitle = catatan.isNotEmpty ? catatan : 'Periode $periodLabel';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: RiwayatNewsCard(
        category: 'PAY SLIP',
        title: title,
        subtitle: subtitle,
        dateLabel: uploadDate.isEmpty ? periodLabel : uploadDate,
        statusLabel: periodLabel,
        statusColor: AppColors.primary,
        author: isHr ? 'HR' : 'Saya',
        onTap: () {
          Navigator.push(context, MaterialPageRoute<void>(builder: (_) => RiwayatDetailScreen(
            title: title,
            category: 'Pay Slip',
            dateLabel: uploadDate.isEmpty ? periodLabel : uploadDate,
            statusLabel: periodLabel,
            statusColor: AppColors.primary,
            author: isHr ? 'HR' : 'Saya',
            description: catatan,
            items: <RiwayatDetailItem>[
              RiwayatDetailItem(label: 'Periode', value: periodLabel),
              if (employeeName.isNotEmpty) RiwayatDetailItem(label: 'Karyawan', value: employeeName),
              if (uploadDate.isNotEmpty) RiwayatDetailItem(label: 'Diunggah', value: uploadDate),
            ],
            actions: <Widget>[
              if (fileUrl.isNotEmpty) OutlinedButton.icon(onPressed: () => onOpen(fileUrl), icon: const Icon(Icons.download_rounded, size: 16), label: const Text('Buka / Unduh File')),
              if (onEdit != null) OutlinedButton.icon(onPressed: () { Navigator.pop(context); onEdit!(); }, icon: const Icon(Icons.edit_outlined, size: 16), label: const Text('Edit')),
              if (onDelete != null) OutlinedButton.icon(onPressed: () { Navigator.pop(context); onDelete!(); }, icon: const Icon(Icons.delete_outline, size: 16), label: const Text('Hapus')),
            ],
          )));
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

  Future<void> _pickFiles() async {
    try {
      final FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.any,
        allowMultiple: true,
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
      AppToast.warning('Judul wajib diisi');
      return;
    }
    if (!_isEdit && _files.isEmpty) {
      AppToast.warning('Silakan lampirkan file slip gaji');
      return;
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
      for (final PlatformFile file in _files) {
        await EmployeeRequest.attachPlatformFile(
          request,
          file,
          fieldNames: const <String>[
            'file[]',
            'file',
            'attachment[]',
            'attachment',
          ],
        );
      }
      final http.StreamedResponse response =
          await request.send().timeout(const Duration(seconds: 40));
      final String respBody = await response.stream.bytesToString();
      dynamic decoded;
      try {
        decoded = jsonDecode(respBody);
      } catch (_) {
        decoded = null;
      }
      final Map<String, dynamic> d =
          decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
      final String serverMsg =
          (d['message'] ?? d['error'] ?? '').toString().trim();
      final dynamic statusRaw = d['status'];
      final bool statusOk = statusRaw == true ||
          statusRaw == 1 ||
          statusRaw?.toString().toLowerCase() == 'true' ||
          statusRaw?.toString().toLowerCase() == 'success';
      final bool ok = (response.statusCode == 200 || response.statusCode == 201) &&
          (statusRaw == null || statusOk);
      if (ok) {
        if (mounted) Navigator.pop(context, true);
      } else {
        AppToast.error(
          serverMsg.isNotEmpty
              ? serverMsg
              : 'Gagal menyimpan slip (HTTP ${response.statusCode})',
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

  IconData _fileIcon(String name) {
    final String ext = name.split('.').last.toLowerCase();
    if (<String>{'pdf'}.contains(ext)) return Icons.picture_as_pdf_outlined;
    if (<String>{'xls', 'xlsx', 'csv'}.contains(ext)) return Icons.table_chart_outlined;
    if (<String>{'doc', 'docx'}.contains(ext)) return Icons.description_outlined;
    if (<String>{'jpg', 'jpeg', 'png', 'gif', 'webp', 'heic'}.contains(ext)) return Icons.image_outlined;
    if (<String>{'zip', 'rar', '7z'}.contains(ext)) return Icons.folder_zip_outlined;
    return Icons.insert_drive_file_outlined;
  }

  String _fileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  Widget _buildFileField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (_files.isNotEmpty) ...<Widget>[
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
                  Icon(_fileIcon(_files[i].name), size: 20, color: AppColors.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          _files[i].name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                        Text(
                          _fileSize(_files[i].size),
                          style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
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
        ],
        OutlinedButton.icon(
          onPressed: _pickFiles,
          icon: const Icon(Icons.attach_file),
          label: Text(_files.isEmpty ? 'Pilih File (Semua Jenis File)' : 'Tambah File Lain'),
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
                : const Text('Simpan'),
          ),
        ),
      ],
    );
  }
}
