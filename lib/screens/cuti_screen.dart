import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../widgets/glass_app_bar.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../config/api_config.dart';
import '../services/app_session.dart';
import '../services/company_option_service.dart';
import '../services/cuti_kategori.dart';
import '../services/pengajuan_kategori_service.dart';
import '../services/cuti_refresh.dart';
import '../services/employee_request.dart';
import '../services/leave_balance.dart';
import '../services/leave_leader_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_text_field.dart';
import '../widgets/app_toast.dart';
import '../widgets/primary_button.dart';
import '../widgets/section_card.dart';
import '../widgets/status_badge.dart';
import '../widgets/app_refresh_indicator.dart';

class CutiScreen extends StatefulWidget {
  const CutiScreen({
    super.key,
    this.embedded = false,
    this.onlyHistory = false,
  });

  /// Saat true, widget dirender tanpa Scaffold untuk disisipkan di halaman lain.
  final bool embedded;

  /// Saat true, hanya menampilkan riwayat (dipakai tab Riwayat Cuti).
  final bool onlyHistory;

  @override
  State<CutiScreen> createState() => _CutiScreenState();
}

class _CutiScreenState extends State<CutiScreen>
    with WidgetsBindingObserver {
  static String get _cutiUrl => EmployeeRequest.leaveCreate().toString();
  static String get _cutiFallbackUrl =>
      ApiConfig.uri('leave-requests.php').toString();
  static Future<String> _riwayatUrl() async {
    final int? employeeId = await AppSession.currentEmployeeId();
    final String? role = await AppSession.resolveRole();
    return EmployeeRequest.leaveHistory(
      employeeId,
      role: role,
      scope: 'personal',
    ).toString();
  }

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _reasonController = TextEditingController();
  final TextEditingController _startDateController = TextEditingController();
  final TextEditingController _endDateController = TextEditingController();
  final TextEditingController _daysController = TextEditingController();
  final TextEditingController _jamMulaiController = TextEditingController();
  final TextEditingController _jamSelesaiController = TextEditingController();
  final TextEditingController _penggantiController = TextEditingController();

  DateTime? _startDate;
  DateTime? _endDate;
  String? _kategori;
  Uint8List? _suratDokterBytes;
  String? _suratDokterNama;
  TimeOfDay? _jamMulai;
  TimeOfDay? _jamSelesai;
  int? _replacementId;
  String? _penggantiError;
  List<_EmployeeOption> _employees = const [];
  List<LeaveLeader> _leaders = const <LeaveLeader>[];
  int? _selectedLeaderId;
  bool _isLoadingLeaders = true;
  int _leaderFieldToken = 0;
  bool _isHr = false;
  bool _isLoadingEmployees = true;
  bool _isSubmitting = false;
  MyLeaveQuota? _myQuota;
  bool _isQuotaLoading = false;
  int _formResetToken = 0;
  bool _isLoadingRiwayat = true;
  String? _riwayatError;
  List<_RiwayatCuti> _riwayat = const [];
  List<String> _daftarKategori = CutiKategori.daftar;
  final Set<int> _deletingIds = <int>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    CutiRefresh.revision.addListener(_onCutiChanged);
    CompanyOptionService.revision.addListener(_onOptionsChanged);
    LeaveLeaderService.revision.addListener(_onLeadersChanged);
    _loadRole();
    _muatKategori();
    if (!widget.onlyHistory) _fetchLeaders();
  }

  void _onLeadersChanged() {
    if (!mounted || widget.onlyHistory) return;
    _fetchLeaders();
  }

  void _onOptionsChanged() => _muatKategori();

  Future<void> _muatKategori() async {
    final List<String> daftar = await PengajuanKategoriService.cuti();
    if (!mounted) return;
    setState(() => _daftarKategori = daftar);
  }

  Future<void> _fetchLeaders() async {
    if (!mounted) return;
    setState(() => _isLoadingLeaders = true);
    try {
      final int? currentUserId = await AppSession.resolveUserId();
      final LeaveLeadersResult result =
          await LeaveLeaderService.fetch(includeEligible: false);
      if (!mounted) return;
      final List<LeaveLeader> leaders = LeaveLeaderService.tanpaDiriSendiri(
        result.leaders,
        currentUserId,
      );
      setState(() {
        _leaders = leaders;
        _isLoadingLeaders = false;
        if (_selectedLeaderId != null &&
            !leaders.any((LeaveLeader l) => l.userId == _selectedLeaderId)) {
          _selectedLeaderId = null;
          _leaderFieldToken++;
        }
      });
    } on LeaveLeaderException catch (e) {
      if (!mounted) return;
      setState(() {
        _leaders = const <LeaveLeader>[];
        _isLoadingLeaders = false;
        _selectedLeaderId = null;
        _leaderFieldToken++;
      });
      _showMessage(e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _leaders = const <LeaveLeader>[];
        _isLoadingLeaders = false;
        _selectedLeaderId = null;
        _leaderFieldToken++;
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _onCutiChanged();
  }

  void _onCutiChanged() {
    if (!mounted) return;
    _fetchRiwayatCuti();

    CutiRefresh.lastUpdate.value = null;
  }

  Future<void> _loadRole() async {
    final String? role = await AppSession.resolveRole();
    if (!mounted) return;
    setState(() => _isHr = AppSession.isHrRole(role));
    await Future.wait<void>(<Future<void>>[
      _fetchMyQuota(),
      _fetchRiwayatCuti(),
      _fetchEmployees(),
    ]);
  }

  Future<void> _fetchMyQuota() async {
    if (!mounted) return;
    setState(() => _isQuotaLoading = true);
    try {
      final MyLeaveQuota? quota = await LeaveBalanceService.fetchMine();
      if (!mounted) return;
      setState(() {
        _myQuota = quota ?? LeaveBalanceService.lastQuota;
        _isQuotaLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _myQuota = LeaveBalanceService.lastQuota;
        _isQuotaLoading = false;
      });
    }
  }

  Future<void> _fetchEmployees() async {
    if (!mounted) return;
    LeaveEmployeeError.message = null;
    setState(() => _isLoadingEmployees = true);
    try {
      final String? token = await AppSession.resolveToken();
      final http.Response response = await http
          .get(
            ApiConfig.uri('employees.php'),
            headers: ApiConfig.authHeaders(token),
          )
          .timeout(const Duration(seconds: 30));
      if (!mounted) return;
      if (response.statusCode != 200) {
        LeaveEmployeeError.message =
            'Gagal memuat karyawan (HTTP ${response.statusCode})';
        setState(() => _isLoadingEmployees = false);
        return;
      }
      final dynamic decoded = jsonDecode(response.body);
      dynamic raw = decoded;
      if (decoded is Map<String, dynamic>) raw = decoded['data'];
      if (raw is! List) {
        LeaveEmployeeError.message = 'Format daftar karyawan tidak valid';
        setState(() => _isLoadingEmployees = false);
        return;
      }
      final List<_EmployeeOption> parsed = raw
          .whereType<Map<String, dynamic>>()
          .map<_EmployeeOption>(
            (Map<String, dynamic> item) => _EmployeeOption.fromJson(item),
          )
          .toList();
      setState(() {
        _employees = parsed;
        _isLoadingEmployees = false;
        if (_employees.isEmpty) {
          LeaveEmployeeError.message = 'Belum ada karyawan aktif tersedia';
        }
      });
    } catch (e) {
      LeaveEmployeeError.message = 'Gagal terhubung ke server: $e';
      if (mounted) setState(() => _isLoadingEmployees = false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    CutiRefresh.revision.removeListener(_onCutiChanged);
    CompanyOptionService.revision.removeListener(_onOptionsChanged);
    LeaveLeaderService.revision.removeListener(_onLeadersChanged);
    _titleController.dispose();
    _reasonController.dispose();
    _startDateController.dispose();
    _endDateController.dispose();
    _daysController.dispose();
    _jamMulaiController.dispose();
    _jamSelesaiController.dispose();
    _penggantiController.dispose();
    super.dispose();
  }

  String _formatDate(DateTime date) {
    final String day = date.day.toString().padLeft(2, '0');
    final String month = date.month.toString().padLeft(2, '0');
    final String year = (date.year % 100).toString().padLeft(2, '0');
    return '$day/$month/$year';
  }

  String _formatApiDate(DateTime date) {
    final String day = date.day.toString().padLeft(2, '0');
    final String month = date.month.toString().padLeft(2, '0');
    return '${date.year}-$month-$day';
  }

  static String _formatJamText(String value) {
    final List<String> parts = value.trim().split(':');
    if (parts.length < 2) return value.trim();
    return '${parts[0].padLeft(2, '0')}:${parts[1].padLeft(2, '0')}';
  }

  bool get _isSetengahHari => CutiKategori.isSetengahHari(_kategori);

  bool get _isCutiSakit => CutiKategori.isSakit(_kategori);

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  static DateTime _nextWorkingDay(DateTime date) {
    DateTime d = _dateOnly(date);
    while (d.weekday == DateTime.saturday || d.weekday == DateTime.sunday) {
      d = d.add(const Duration(days: 1));
    }
    return d;
  }

  static bool _isWorkingDay(DateTime day) =>
      day.weekday != DateTime.saturday && day.weekday != DateTime.sunday;

  static int _calculateWorkingDays(DateTime start, DateTime end) {
    DateTime s = _dateOnly(start);
    final DateTime e = _dateOnly(end);
    if (e.isBefore(s)) return 0;
    int count = 0;
    while (!s.isAfter(e)) {
      if (_isWorkingDay(s)) count++;
      s = s.add(const Duration(days: 1));
    }
    return count;
  }

  static DateTime _addWorkingDays(DateTime start, int workingDays) {
    DateTime d = _nextWorkingDay(start);
    int remaining = workingDays <= 0 ? 1 : workingDays;
    while (remaining > 1) {
      d = d.add(const Duration(days: 1));
      if (_isWorkingDay(d)) remaining--;
    }
    return d;
  }

  double? get _remainingLeaveQuota {
    final double? sisa = _myQuota?.remainingDays ?? LeaveBalanceService.lastQuota?.remainingDays;
    if (sisa == null) return null;
    return sisa < 0 ? 0 : sisa;
  }

  double get _requestedWorkingDays {
    if (_isSetengahHari) return 0.5;
    final double? parsed = double.tryParse(_daysController.text.trim().replaceAll(',', '.'));
    return parsed ?? 0;
  }

  bool get _exceedsLeaveQuota {
    if (_isHr) return false;
    final double? sisa = _remainingLeaveQuota;
    if (sisa == null) return false;
    return _requestedWorkingDays > sisa;
  }

  void _updateDuration() {
    if (_isSetengahHari) {
      _daysController.text = '0.5';
      return;
    }
    final DateTime? start = _startDate;
    final DateTime? end = _endDate;
    if (start == null || end == null) {
      _daysController.text = '';
      return;
    }
    final int days = _calculateWorkingDays(start, end);
    // Dihitung otomatis: hanya hari kerja Senin-Jumat.
    _daysController.text = days > 0 ? days.toString() : '';
  }

  void _onKategoriChanged(String? value) {
    setState(() {
      _kategori = value;
      if (!CutiKategori.isSakit(value)) {
        _suratDokterBytes = null;
        _suratDokterNama = null;
      }
      if (_isSetengahHari && _startDate != null) {
        _endDate = _startDate;
        _endDateController.text = _formatDate(_startDate!);
      }
      _updateDuration();
    });
  }

  /// Surat dokter hanya berupa foto; PDF/dokumen lain tidak diterima.
  Future<void> _pilihSuratDokter() async {
    try {
      final XFile? foto = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 70,
        maxWidth: 1600,
      );
      if (foto == null) return;
      final String nama = foto.name.toLowerCase();
      final String mime = (foto.mimeType ?? '').toLowerCase();
      final bool isFoto = mime.startsWith('image/') ||
          RegExp(r'\.(jpe?g|png|webp|heic|heif|bmp|gif)$').hasMatch(nama);
      if (!isFoto) {
        _showMessage('Surat dokter harus berupa foto (JPG/PNG/WebP).');
        return;
      }
      final Uint8List bytes = await foto.readAsBytes();
      if (!mounted) return;
      if (bytes.isEmpty) {
        _showMessage('Foto surat dokter kosong, silakan pilih ulang.');
        return;
      }
      setState(() {
        _suratDokterBytes = bytes;
        _suratDokterNama = foto.name;
      });
    } catch (e) {
      if (mounted) _showMessage('Gagal mengambil foto surat dokter: $e');
    }
  }

  void _hapusSuratDokter() {
    setState(() {
      _suratDokterBytes = null;
      _suratDokterNama = null;
    });
  }

  /// Data URL foto surat dokter untuk dikirim bersama pengajuan.
  String? get _suratDokterDataUrl {
    final Uint8List? bytes = _suratDokterBytes;
    if (bytes == null || bytes.isEmpty) return null;
    final String nama = (_suratDokterNama ?? '').toLowerCase();
    final String mime = nama.endsWith('.png')
        ? 'image/png'
        : nama.endsWith('.webp')
            ? 'image/webp'
            : 'image/jpeg';
    return 'data:$mime;base64,${base64Encode(bytes)}';
  }

  String _formatJam(TimeOfDay time) =>
      '${time.hour.toString().padLeft(2, '0')}:'
      '${time.minute.toString().padLeft(2, '0')}';

  Future<void> _pickTime({required bool isStart}) async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: isStart
          ? (_jamMulai ?? const TimeOfDay(hour: 8, minute: 0))
          : (_jamSelesai ?? const TimeOfDay(hour: 12, minute: 0)),
      helpText: isStart ? 'Pilih jam mulai cuti' : 'Pilih jam selesai cuti',
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isStart) {
        _jamMulai = picked;
        _jamMulaiController.text = _formatJam(picked);
      } else {
        _jamSelesai = picked;
        _jamSelesaiController.text = _formatJam(picked);
      }
    });
  }

  Future<void> _pickDate({required bool isStart}) async {
    final DateTime now = _nextWorkingDay(DateTime.now());
    final DateTime firstDate = _nextWorkingDay(DateTime(now.year - 1, 1, 1));
    final DateTime lastDate = _nextWorkingDay(DateTime(now.year + 2, 12, 31));

    DateTime initialDate = isStart
        ? _nextWorkingDay(_startDate ?? now)
        : _nextWorkingDay(_endDate ?? _startDate ?? now);
    final DateTime minDate = isStart ? firstDate : _nextWorkingDay(_startDate ?? firstDate);
    if (initialDate.isBefore(minDate)) initialDate = minDate;
    if (initialDate.isAfter(lastDate)) initialDate = lastDate;

    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: minDate,
      lastDate: lastDate,
      selectableDayPredicate: (DateTime day) =>
          day.weekday != DateTime.saturday && day.weekday != DateTime.sunday,
      helpText: isStart ? 'Pilih tanggal mulai' : 'Pilih tanggal selesai',
    );

    if (picked == null) return;

    setState(() {
      final DateTime selected = _nextWorkingDay(picked);
      if (isStart) {
        _startDate = selected;
        _startDateController.text = _formatDate(selected);
        if (_isSetengahHari) {
          _endDate = selected;
          _endDateController.text = _formatDate(selected);
        } else if (_endDate != null && _endDate!.isBefore(selected)) {
          _endDate = _addWorkingDays(selected, _requestedWorkingDays > 0 ? _requestedWorkingDays.round() : 1);
          _endDateController.text = _formatDate(_endDate!);
        }
      } else if (!_isSetengahHari) {
        _endDate = selected;
        _endDateController.text = _formatDate(selected);
      }
      _updateDuration();
    });
  }

  Widget _buildSuratDokterField() {
    final Uint8List? bytes = _suratDokterBytes;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            const Expanded(
              child: Text(
                'Lampirkan Surat Dokter',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            Text(
              'Opsional',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary.withValues(alpha: 0.9),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (bytes == null)
          InkWell(
            onTap: _pilihSuratDokter,
            borderRadius: BorderRadius.circular(14),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
              decoration: BoxDecoration(
                color: AppColors.field,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
              child: const Row(
                children: <Widget>[
                  Icon(
                    Icons.add_a_photo_outlined,
                    size: 20,
                    color: AppColors.primary,
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Pilih foto surat dokter',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Hanya file foto, tidak wajib dilampirkan.',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          )
        else
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.field,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.memory(
                    bytes,
                    width: 76,
                    height: 76,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        _suratDokterNama ?? 'Surat dokter',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${(bytes.length / 1024).toStringAsFixed(0)} KB',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      Wrap(
                        spacing: 4,
                        children: <Widget>[
                          TextButton.icon(
                            onPressed: _pilihSuratDokter,
                            icon: const Icon(Icons.swap_horiz_rounded, size: 16),
                            label: const Text('Ganti'),
                            style: TextButton.styleFrom(
                              padding: EdgeInsets.zero,
                              minimumSize: const Size(0, 30),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                          ),
                          TextButton.icon(
                            onPressed: _hapusSuratDokter,
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 16,
                              color: AppColors.danger,
                            ),
                            label: const Text(
                              'Hapus',
                              style: TextStyle(color: AppColors.danger),
                            ),
                            style: TextButton.styleFrom(
                              padding: EdgeInsets.zero,
                              minimumSize: const Size(0, 30),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (_isSubmitting) return;

    final String title = _titleController.text.trim();
    final String reason = _reasonController.text.trim();
    final DateTime? startDate = _startDate;
    final DateTime? endDate = _endDate;

    if (title.isEmpty) {
      _formKey.currentState?.validate();
      _showMessage('Judul cuti tidak boleh kosong');
      return;
    }

    if (reason.isEmpty) {
      _formKey.currentState?.validate();
      _showMessage('Alasan cuti tidak boleh kosong');
      return;
    }

    if (_kategori == null) {
      _formKey.currentState?.validate();
      _showMessage('Kategori cuti wajib dipilih');
      return;
    }

    if (_isSetengahHari && (_jamMulai == null || _jamSelesai == null)) {
      _formKey.currentState?.validate();
      _showMessage('Jam mulai dan jam selesai cuti wajib diisi');
      return;
    }

    if (startDate == null || endDate == null) {
      _formKey.currentState?.validate();
      _showMessage('Tanggal mulai dan selesai harus dipilih');
      return;
    }

    if (endDate.isBefore(startDate)) {
      _showMessage('Tanggal selesai tidak boleh sebelum tanggal mulai');
      return;
    }

    if (_selectedLeaderId == null) {
      _showMessage('Pilih SLT pemberi persetujuan terlebih dahulu');
      return;
    }

    if (_replacementId == null) {
      setState(() => _penggantiError = 'Pilih karyawan pengganti');
      _showMessage('Pilih karyawan pengganti terlebih dahulu');
      return;
    }

    if (!_formKey.currentState!.validate()) return;

    final int? employeeId = await AppSession.currentEmployeeId();
    final String? roleSekarang = await AppSession.resolveRole();
    final bool akunHr = AppSession.isHrRole(roleSekarang);
    if (employeeId == null && !akunHr) {
      _showMessage('employee_id tidak ditemukan. Silakan login ulang.');
      return;
    }

    if (!akunHr) {
      final MyLeaveQuota? kuota = _myQuota ?? LeaveBalanceService.lastQuota ?? await LeaveBalanceService.fetchMine();
      final double? sisa = kuota?.remainingDays;
      final double diajukan = _requestedWorkingDays;
      if (sisa != null && diajukan > sisa) {
        _showMessage(
          'Melebihi sisa kuota cuti Anda (${MyLeaveQuota.formatHari(sisa)})',
        );
        return;
      }
    }

    setState(() => _isSubmitting = true);

    try {
      final String? token = await AppSession.resolveToken();
      final num? hari = num.tryParse(_daysController.text.trim());
      final String? suratDokter =
          _isCutiSakit ? _suratDokterDataUrl : null;
      final String body = jsonEncode(
        EmployeeRequest.leaveCreatePayload(
          employeeId: employeeId,
          title: title,
          reason: reason,
          startDate: _formatApiDate(startDate),
          endDate: _formatApiDate(endDate),
          leaderUserId: _selectedLeaderId!,
          replacementEmployeeId: _replacementId,
          days: hari,
          category: _kategori,
          startTime: _jamMulai != null ? _formatJam(_jamMulai!) : null,
          endTime: _jamSelesai != null ? _formatJam(_jamSelesai!) : null,
          employeeName: AppSession.name?.trim(),
          nik: AppSession.username?.trim(),
          suratDokter: suratDokter,
          allowMissingEmployee: akunHr,
        ),
      );

      http.Response response;
      try {
        response = await http
            .post(
              Uri.parse(_cutiUrl),
              headers: ApiConfig.authHeaders(token),
              body: body,
            )
            .timeout(const Duration(seconds: 30));

        if (response.statusCode == 404 || response.statusCode == 405) {
          response = await http
              .post(
                Uri.parse(_cutiFallbackUrl),
                headers: ApiConfig.authHeaders(token),
                body: jsonEncode(<String, dynamic>{
                  'action': 'create',
                  'employee_id': ?employeeId,
                  'title': title,
                  'reason': reason.isEmpty ? title : '$title - $reason',
                  'start_date': _formatApiDate(startDate),
                  'end_date': _formatApiDate(endDate),
                  'replacement_employee_id': _replacementId,
                  'leader_user_id': _selectedLeaderId,
                  'leader_id': _selectedLeaderId,
                  'slt_id': _selectedLeaderId,
                  'days': hari,
                  'category': _kategori,
                  'start_time':
                      _jamMulai != null ? _formatJam(_jamMulai!) : null,
                  'end_time':
                      _jamSelesai != null ? _formatJam(_jamSelesai!) : null,
                  'surat_dokter': ?suratDokter,
                }),
              )
              .timeout(const Duration(seconds: 30));
        }
      } catch (_) {
        if (!mounted) return;
        _showMessage('Gagal terhubung ke server');
        return;
      }

      if (!mounted) return;

      if (response.statusCode == 200 || response.statusCode == 201) {
        _clearForm();
        _showMessage('Pengajuan cuti berhasil dikirim');
        await Future.wait<void>(<Future<void>>[
          _fetchRiwayatCuti(),
          _fetchEmployees(),
        ]);
        CutiRefresh.notify();
        LeaveBalanceService.refresh();
      } else {
        _showMessage(_apiErrorMessage(response));
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  void _clearForm() {
    _titleController.clear();
    _reasonController.clear();
    _startDateController.clear();
    _endDateController.clear();
    _daysController.clear();
    _jamMulaiController.clear();
    _jamSelesaiController.clear();
    _penggantiController.clear();

    setState(() {
      _startDate = null;
      _endDate = null;
      _kategori = null;
      _suratDokterBytes = null;
      _suratDokterNama = null;
      _jamMulai = null;
      _jamSelesai = null;
      _replacementId = null;
      _penggantiError = null;
      _selectedLeaderId = null;
      _formResetToken++;
    });
  }

  Future<void> _pilihPengganti() async {
    final int? hasil = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _PilihPenggantiSheet(
        employees: _employees,
        selectedId: _replacementId,
      ),
    );
    if (hasil == null || !mounted) return;
    String nama = '';
    for (final _EmployeeOption employee in _employees) {
      if (employee.id == hasil) {
        nama = employee.name;
        break;
      }
    }
    setState(() {
      _replacementId = hasil;
      _penggantiController.text = nama;
      _penggantiError = null;
    });
  }

  String _apiErrorMessage(http.Response response, {String? fallbackMessage}) {
    final String fallback =
        fallbackMessage ??
        'Gagal mengirim pengajuan cuti (HTTP ${response.statusCode}).';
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

  Future<void> _fetchRiwayatCuti() async {
    if (!mounted) return;
    setState(() {
      _isLoadingRiwayat = true;
      _riwayatError = null;
    });

    try {
      final String? token = await AppSession.resolveToken();
      final http.Response response = await http
          .get(Uri.parse(await _riwayatUrl()),
              headers: ApiConfig.authHeaders(token))
          .timeout(const Duration(seconds: 30));

      if (!mounted) return;

      if (response.statusCode == 200) {
        final List<_RiwayatCuti> parsed = _parseRiwayatCuti(response.body);
        final int? currentUserId = await AppSession.resolveUserId();
        final int? currentEmployeeId = await AppSession.currentEmployeeId();
        final List<_RiwayatCuti> filtered = parsed.where((_RiwayatCuti item) {
          final bool matchUser =
              currentUserId != null && item.userId > 0 && item.userId == currentUserId;
          final bool matchEmployee = currentEmployeeId != null &&
              currentEmployeeId > 0 &&
              item.employeeId > 0 &&
              item.employeeId == currentEmployeeId;
          return matchUser || matchEmployee;
        }).toList();
        if (!mounted) return;
        setState(() {
          _riwayat = filtered;
          _isLoadingRiwayat = false;
        });
      } else {
        setState(() {
          _riwayatError = _apiErrorMessage(
            response,
            fallbackMessage:
                'Gagal memuat riwayat cuti (HTTP ${response.statusCode}).',
          );
          _isLoadingRiwayat = false;
        });
      }
    } on EmployeeIdMissingException {
      if (!mounted) return;
      setState(() {
        _riwayatError =
            'employee_id tidak ditemukan. Silakan login ulang.';
        _isLoadingRiwayat = false;
      });
    } on FormatException {
      if (!mounted) return;
      setState(() {
        _riwayatError = 'Format data riwayat cuti tidak valid.';
        _isLoadingRiwayat = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _riwayatError = 'Gagal terhubung ke server';
        _isLoadingRiwayat = false;
      });
    }
  }

  Future<void> _hapusCuti(_RiwayatCuti item) async {
    if (item.id <= 0 || _deletingIds.contains(item.id)) return;

    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('Hapus riwayat cuti'),
        content: Text(
          'Yakin ingin menghapus riwayat cuti${item.employeeName.isEmpty ? '' : ' ${item.employeeName}'} ini?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    setState(() => _deletingIds.add(item.id));
    try {
      final String? token = await AppSession.resolveToken();
      final http.Response response = await http
          .post(
            ApiConfig.uri('hapus_cuti.php'),
            headers: ApiConfig.authHeaders(token),
            body: jsonEncode(<String, int>{'id': item.id}),
          )
          .timeout(const Duration(seconds: 30));

      if (!mounted) return;
      if (response.statusCode == 200) {
        _showMessage('Riwayat cuti berhasil dihapus');
        await _fetchRiwayatCuti();
      } else {
        _showMessage(_apiErrorMessage(
          response,
          fallbackMessage: 'Gagal menghapus riwayat cuti.',
        ));
      }
    } catch (_) {
      if (mounted) _showMessage('Gagal terhubung ke server');
    } finally {
      if (mounted) {
        setState(() => _deletingIds.remove(item.id));
      }
    }
  }

  List<_RiwayatCuti> _parseRiwayatCuti(String body) {
    if (body.trim().isEmpty) return const [];

    final dynamic decoded = jsonDecode(body);
    dynamic rawData = decoded;

    if (decoded is Map<String, dynamic>) {
      rawData =
          decoded['data'] ??
          decoded['riwayat'] ??
          decoded['result'] ??
          decoded['riwayat_cuti'];
    }

    if (rawData is! List) return const [];

    return rawData
        .whereType<Map<String, dynamic>>()
        .map(_RiwayatCuti.fromJson)
        .toList();
  }

  String _formatRiwayatDate(String value) {
    final String trimmed = value.trim();
    if (trimmed.isEmpty || trimmed == '-') return '-';

    final DateTime? parsed = _parseDateValue(trimmed);
    if (parsed == null) return trimmed;

    return DateFormat('d MMMM yyyy', 'id_ID').format(parsed);
  }

  DateTime? _parseDateValue(String value) {
    final DateTime? parsed = DateTime.tryParse(value);
    if (parsed != null) return parsed;

    final int? timestamp = int.tryParse(value);
    if (timestamp == null) return null;

    final bool inSeconds = timestamp.abs() < 100000000000;
    return DateTime.fromMillisecondsSinceEpoch(
      inSeconds ? timestamp * 1000 : timestamp,
    );
  }

  String _statusLabel(String status) {
    final String normalized = status.trim().toLowerCase();

    if (normalized.isEmpty ||
        normalized == '-' ||
        normalized == 'menunggu' ||
        normalized == 'pending') {
      return 'Menunggu';
    }
    if (normalized == 'disetujui' ||
        normalized == 'approved' ||
        normalized == 'approve') {
      return 'Disetujui';
    }
    if (normalized == 'ditolak' ||
        normalized == 'rejected' ||
        normalized == 'reject') {
      return 'Ditolak';
    }

    switch (normalized) {
      case '1':
        return 'Menunggu';
      case '2':
        return 'Disetujui';
      case '3':
        return 'Ditolak';
    }

    return status;
  }

  Color _statusColor(String status) {
    switch (_statusLabel(status)) {
      case 'Disetujui':
        return AppColors.success;
      case 'Ditolak':
        return AppColors.danger;
      default:
        return AppColors.pending;
    }
  }

  Map<String, int> _ringkasanStatusBulanIni() {
    final DateTime now = DateTime.now();
    int menunggu = 0;
    int disetujui = 0;
    int ditolak = 0;

    for (final _RiwayatCuti item in _riwayat) {
      final DateTime? dibuat = DateTime.tryParse(item.createdAt.trim());
      if (dibuat == null ||
          dibuat.year != now.year ||
          dibuat.month != now.month) {
        continue;
      }
      switch (_statusLabel(item.status)) {
        case 'Menunggu':
          menunggu++;
          break;
        case 'Disetujui':
          disetujui++;
          break;
        case 'Ditolak':
          ditolak++;
          break;
      }
    }

    return <String, int>{
      'menunggu': menunggu,
      'disetujui': disetujui,
      'ditolak': ditolak,
    };
  }

  Future<void> _tampilkanDetailCuti(_RiwayatCuti item) async {
    await showDialog<void>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text(item.type),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_isHr && item.employeeName.isNotEmpty)
                _detailRow('Karyawan', item.employeeName),
              _detailRow('Status', _statusLabel(item.status)),
              if (item.category.isNotEmpty)
                _detailRow('Kategori Cuti', item.category),
              _detailRow('Tanggal', '${item.leavFrom} s.d. ${item.leavTo}'),
              if (CutiKategori.isSetengahHari(item.category) &&
                  item.startTime.isNotEmpty &&
                  item.endTime.isNotEmpty)
                _detailRow(
                  'Jam Cuti',
                  '${_formatJamText(item.startTime)} - '
                  '${_formatJamText(item.endTime)}',
                ),
              if (item.alasan != null && item.alasan!.isNotEmpty)
                _detailRow('Alasan', item.alasan!),
              if (item.komentar != null && item.komentar!.isNotEmpty)
                _detailRow('Komentar HR', item.komentar!),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 4),
          Text(value, style: const TextStyle(fontSize: 14)),
        ],
      ),
    );
  }

  Widget _buildRiwayatCuti() {
    if (_isLoadingRiwayat) {
      return const SectionCard(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 28),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }

    if (_riwayatError != null) {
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
              _riwayatError!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 12),
            TextButton.icon(
              onPressed: _fetchRiwayatCuti,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Coba lagi'),
            ),
          ],
        ),
      );
    }

    if (_riwayat.isEmpty) {
      return const SectionCard(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 26),
          child: Center(
            child: Text(
              'Belum ada riwayat cuti',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
          ),
        ),
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _riwayat.length,
      itemBuilder: (BuildContext context, int index) {
        final _RiwayatCuti item = _riwayat[index];
        final String statusLabel = _statusLabel(item.status);
        final Color statusColor = _statusColor(item.status);
        final bool isDeleting = _deletingIds.contains(item.id);

        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: InkWell(
            onTap: () => _tampilkanDetailCuti(item),
            borderRadius: BorderRadius.circular(20),
            child: SectionCard(
              padding: const EdgeInsets.all(16),
              child: Row(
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
                      Icons.event_note_outlined,
                      size: 21,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                item.type,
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
                            Flexible(
                              child: StatusBadge(
                                label: statusLabel,
                                color: statusColor,
                              ),
                            ),
                          ],
                        ),
                        if (item.category.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          StatusBadge(
                            label: 'Kategori: ${item.category}',
                            color: AppColors.primary,
                            icon: Icons.category_outlined,
                          ),
                        ],
                        if (CutiKategori.isSetengahHari(item.category) &&
                            item.startTime.isNotEmpty &&
                            item.endTime.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            'Jam: ${_formatJamText(item.startTime)} - '
                            '${_formatJamText(item.endTime)}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                        if (_isHr && item.employeeName.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              const Icon(
                                Icons.person_outline_rounded,
                                size: 14,
                                color: AppColors.textSecondary,
                              ),
                              const SizedBox(width: 5),
                              Expanded(
                                child: Text(
                                  item.employeeName,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            const Icon(
                              Icons.date_range_rounded,
                              size: 14,
                              color: AppColors.textSecondary,
                            ),
                            const SizedBox(width: 5),
                            Expanded(
                              child: Text(
                                '${_formatRiwayatDate(item.leavFrom)} - '
                                '${_formatRiwayatDate(item.leavTo)}',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  height: 1.35,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (item.alasan != null && item.alasan!.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            item.alasan!,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              height: 1.35,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                        if (item.komentar != null &&
                            item.komentar!.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            'Komentar HR: ${item.komentar}',
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                        if (item.targetLeaderName.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            'Tujuan Persetujuan: ${item.targetLeaderName}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                        if (statusLabel == 'Disetujui' &&
                            item.approvedByName.isNotEmpty) ...[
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
                        if (statusLabel == 'Ditolak' &&
                            item.approvedByName.isNotEmpty) ...[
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
                              'Catatan: ${item.catatanLeader}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ],
                        if (_isHr && item.id > 0) ...[
                          const SizedBox(height: 10),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton.icon(
                              onPressed: isDeleting
                                  ? null
                                  : () => _hapusCuti(item),
                              style: TextButton.styleFrom(
                                foregroundColor: AppColors.danger,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                              ),
                              icon: isDeleting
                                  ? const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.delete_outline_rounded,
                                      size: 17,
                                    ),
                              label: Text(
                                isDeleting ? 'Menghapus...' : 'Hapus',
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final Map<String, int> ringkasan = _ringkasanStatusBulanIni();
    final int totalPengajuan =
        (ringkasan['menunggu'] ?? 0) +
        (ringkasan['disetujui'] ?? 0) +
        (ringkasan['ditolak'] ?? 0);
    final Widget formSection = Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Pengajuan Cuti',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Ajukan cuti dan pantau status persetujuannya.',
                  style: TextStyle(
                    fontSize: 13.5,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 16),
                _StatusSummary(
                  menunggu: ringkasan['menunggu'] ?? 0,
                  disetujui: ringkasan['disetujui'] ?? 0,
                  ditolak: ringkasan['ditolak'] ?? 0,
                  totalPengajuan: totalPengajuan,
                ),
                const SizedBox(height: 16),
                SectionCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Detail pengajuan',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 18),
                      AppTextField(
                        label: 'Judul Cuti',
                        hint: 'Contoh: Cuti Tahunan / Urusan Keluarga',
                        controller: _titleController,
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Judul cuti tidak boleh kosong';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 18),
                      AppTextField(
                        label: 'Alasan Cuti',
                        hint: 'Ceritakan alasan pengajuan cutimu',
                        controller: _reasonController,
                        maxLines: 4,
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Alasan cuti tidak boleh kosong';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 18),
                      DropdownButtonFormField<String>(
                        key: ValueKey<String>('kategori_$_formResetToken'),
                        initialValue: _kategori,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Kategori Cuti',
                          prefixIcon: Icon(Icons.category_outlined),
                        ),
                        hint: const Text('Pilih kategori cuti'),
                        items: _daftarKategori
                            .map(
                              (String value) => DropdownMenuItem<String>(
                                value: value,
                                child: Text(
                                  value,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        validator: (String? value) =>
                            value == null ? 'Kategori cuti wajib dipilih' : null,
                        onChanged: _onKategoriChanged,
                      ),
                      const SizedBox(height: 18),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.primary.withValues(alpha: 0.18)),
                        ),
                        child: Text(
                          _isQuotaLoading
                              ? 'Sisa Kuota Cuti: Memuat...'
                              : 'Sisa Kuota Cuti: ${_remainingLeaveQuota == null ? 'Belum tersedia' : MyLeaveQuota.formatHari(_remainingLeaveQuota!)}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                      if (_isCutiSakit) ...[
                        const SizedBox(height: 18),
                        _buildSuratDokterField(),
                      ],
                      const SizedBox(height: 12),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: AppTextField(
                              label: 'Tanggal Mulai',
                              hint: 'dd/mm/yy',
                              controller: _startDateController,
                              readOnly: true,
                              onTap: () => _pickDate(isStart: true),
                              suffixIcon: const Icon(
                                Icons.calendar_today_outlined,
                                size: 18,
                                color: AppColors.textSecondary,
                              ),
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Pilih tanggal';
                                }
                                return null;
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: AppTextField(
                              label: 'Tanggal Selesai',
                              hint: 'dd/mm/yy',
                              controller: _endDateController,
                              readOnly: true,
                              onTap: () => _pickDate(isStart: false),
                              suffixIcon: const Icon(
                                Icons.calendar_today_outlined,
                                size: 18,
                                color: AppColors.textSecondary,
                              ),
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Pilih tanggal';
                                }
                                return null;
                              },
                            ),
                          ),
                        ],
                      ),
                      if (_exceedsLeaveQuota) ...[
                        const SizedBox(height: 8),
                        Text(
                          'Melebihi sisa kuota cuti Anda (${MyLeaveQuota.formatHari(_remainingLeaveQuota ?? 0)})',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.danger,
                          ),
                        ),
                      ],
                      if (_isSetengahHari) ...[
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.07),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Text(
                            'Cuti Setengah Hari: tanggal selesai sama dengan '
                            'tanggal mulai (0.5 Hari). Jam wajib diisi.',
                            style: TextStyle(
                              fontSize: 11.5,
                              height: 1.35,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: AppTextField(
                                label: 'Jam Mulai Cuti',
                                hint: 'HH:mm',
                                controller: _jamMulaiController,
                                readOnly: true,
                                onTap: () => _pickTime(isStart: true),
                                suffixIcon: const Icon(
                                  Icons.access_time_rounded,
                                  size: 18,
                                  color: AppColors.textSecondary,
                                ),
                                validator: (value) {
                                  if (!_isSetengahHari) return null;
                                  return (value == null || value.isEmpty)
                                      ? 'Jam mulai wajib diisi'
                                      : null;
                                },
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: AppTextField(
                                label: 'Jam Selesai Cuti',
                                hint: 'HH:mm',
                                controller: _jamSelesaiController,
                                readOnly: true,
                                onTap: () => _pickTime(isStart: false),
                                suffixIcon: const Icon(
                                  Icons.access_time_rounded,
                                  size: 18,
                                  color: AppColors.textSecondary,
                                ),
                                validator: (value) {
                                  if (!_isSetengahHari) return null;
                                  return (value == null || value.isEmpty)
                                      ? 'Jam selesai wajib diisi'
                                      : null;
                                },
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 18),
                      DropdownButtonFormField<int>(
                        key: ValueKey<String>('leader_$_formResetToken-$_leaderFieldToken'),
                        initialValue: _selectedLeaderId,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Pilih SLT Pemberi Persetujuan',
                        ),
                        hint: _isLoadingLeaders
                            ? const Text('Memuat SLT...')
                            : const Text('Pilih SLT'),
                        items: _leaders
                            .map(
                              (LeaveLeader leader) => DropdownMenuItem<int>(
                                value: leader.userId,
                                child: Text(
                                  leader.displayName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        validator: (int? value) => value == null
                            ? 'SLT wajib dipilih'
                            : null,
                        onChanged: (int? value) {
                          setState(() => _selectedLeaderId = value);
                        },
                      ),
                      if (!_isLoadingLeaders && _leaders.isEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Row(
                            children: <Widget>[
                              const Expanded(
                                child: Text(
                                  'Daftar SLT belum tersedia atau gagal dimuat.',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.danger,
                                  ),
                                ),
                              ),
                              TextButton.icon(
                                onPressed: _fetchLeaders,
                                icon: const Icon(Icons.refresh_rounded, size: 16),
                                label: const Text('Muat Ulang'),
                                style: TextButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(horizontal: 8),
                                  minimumSize: const Size(0, 32),
                                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                ),
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 18),
                      AppTextField(
                        label: 'Jumlah Hari Kerja',
                        hint: 'Terisi otomatis',
                        controller: _daysController,
                        readOnly: true,
                        suffixIcon: const Padding(
                          padding: EdgeInsets.only(right: 16),
                          child: Center(
                            widthFactor: 1,
                            child: Text(
                              'hari',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Jumlah hari wajib diisi';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Durasi Cuti: ${_requestedWorkingDays == 0 ? '-' : MyLeaveQuota.formatHari(_requestedWorkingDays)} Hari Kerja (Sabtu & Minggu tidak dihitung)',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 18),
                      const Text(
                        'PENGGANTI',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        key: ValueKey<String>('pengganti_$_formResetToken'),
                        controller: _penggantiController,
                        readOnly: true,
                        onTap: _isLoadingEmployees || _employees.isEmpty
                            ? null
                            : _pilihPengganti,
                        decoration: InputDecoration(
                          labelText: 'Karyawan Pengganti',
                          hintText: _isLoadingEmployees
                              ? 'Memuat karyawan...'
                              : (_employees.isEmpty
                                  ? 'Belum ada karyawan tersedia'
                                  : 'Cari dan pilih pengganti'),
                          prefixIcon: const Icon(Icons.swap_horiz_rounded),
                          suffixIcon: const Icon(Icons.search_rounded),
                          errorText: _penggantiError,
                        ),
                        validator: (String? value) =>
                            (value ?? '').trim().isEmpty
                                ? 'Pilih karyawan pengganti'
                                : null,
                      ),
                      if (!_isLoadingEmployees && _employees.isEmpty) ...[
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                LeaveEmployeeError.message ??
                                    'Daftar karyawan belum tersedia',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                            TextButton.icon(
                              onPressed: _fetchEmployees,
                              icon: const Icon(Icons.refresh_rounded, size: 15),
                              label: const Text('Muat ulang'),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 24),
                      PrimaryButton(
                        label: _isSubmitting ? 'Mengirim...' : 'Ajukan Cuti',
                        icon: Icons.send_rounded,
                        isLoading: _isSubmitting,
                        onPressed: _isSubmitting ? null : _submit,
                      ),
                    ],
                  ),
                ),
        ],
      ),
    );

    final Widget content = widget.onlyHistory
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text(
                'Riwayat Cuti',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              _buildRiwayatCuti(),
            ],
          )
        : formSection;

    if (widget.embedded) return content;

    return Scaffold(
      appBar: GlassAppBar(title: const Text('Cuti')),
      body: SafeArea(
        top: false,
        child: AppRefreshIndicator(
          onRefresh: _fetchRiwayatCuti,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
            child: content,
          ),
        ),
      ),
    );
  }
}

class _StatusSummary extends StatelessWidget {
  const _StatusSummary({
    required this.menunggu,
    required this.disetujui,
    required this.ditolak,
    required this.totalPengajuan,
  });

  final int menunggu;
  final int disetujui;
  final int ditolak;
  final int totalPengajuan;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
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
                  border: Border.all(
                    color: AppColors.pending.withValues(alpha: 0.45),
                  ),
                ),
                child: Text(
                  'Total: $totalPengajuan',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _StatusCount(
                  label: 'Menunggu',
                  count: menunggu,
                  color: AppColors.pending,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _StatusCount(
                  label: 'Disetujui',
                  count: disetujui,
                  color: AppColors.success,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _StatusCount(
                  label: 'Ditolak',
                  count: ditolak,
                  color: AppColors.danger,
                ),
              ),
            ],
          ),
        ],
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
        children: [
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
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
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

class _RiwayatCuti {
  const _RiwayatCuti({
    this.id = 0,
    this.employeeName = '',
    this.employeeId = 0,
    this.userId = 0,
    required this.type,
    required this.leavFrom,
    required this.leavTo,
    required this.status,
    this.alasan,
    this.komentar,
    this.targetLeaderName = '',
    this.approvedByName = '',
    this.catatanLeader = '',
    this.leaderUserId = 0,
    this.approvedByUserId = 0,
    this.createdAt = '',
    this.category = '',
    this.startTime = '',
    this.endTime = '',
  });

  factory _RiwayatCuti.fromJson(Map<String, dynamic> json) {
    final String firstName = _stringValue(
      json['first_name'] ?? json['firstName'],
      '',
    );
    final String lastName = _stringValue(
      json['last_name'] ?? json['lastName'],
      '',
    );
    final String fullName = '$firstName $lastName'.trim();

    return _RiwayatCuti(
      id: _intValue(json['id'] ?? json['leave_id']),
      employeeName: _stringValue(
        json['employee_name'] ?? json['name'],
        fullName,
      ),
      employeeId: _intValue(
        json['employee_id'] ?? json['id_employee'] ?? json['id_pegawai'],
      ),
      userId: _intValue(json['user_id'] ?? json['id_user']),
      type: _stringValue(
        json['type'] ?? json['reason'] ?? json['keterangan'],
        '-',
      ),
      leavFrom: _stringValue(
        json['leav_from'] ?? json['leave_from'] ?? json['start_date'],
        '-',
      ),
      leavTo: _stringValue(
        json['leav_to'] ?? json['leave_to'] ?? json['end_date'],
        '-',
      ),
      status: _stringValue(json['staus'] ?? json['status'], '-'),
      alasan: _stringValue(json['reason'] ?? json['alasan'], ''),
      komentar: _stringValue(json['comment'] ?? json['komentar'], ''),
      targetLeaderName: _stringValue(json['target_leader_name'], ''),
      approvedByName: _stringValue(json['approved_by_name'], ''),
      catatanLeader: _stringValue(json['catatan_leader'], ''),
      leaderUserId: _intValue(json['leader_user_id']),
      approvedByUserId: _intValue(json['approved_by_user_id']),
      createdAt: _stringValue(
        json['created_at'] ?? json['tanggal_pengajuan'],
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
  final int employeeId;
  final int userId;
  final String type;
  final String leavFrom;
  final String leavTo;
  final String status;
  final String? alasan;
  final String? komentar;
  final String targetLeaderName;
  final String approvedByName;
  final String catatanLeader;
  final int leaderUserId;
  final int approvedByUserId;
  final String createdAt;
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

class _EmployeeOption {
  const _EmployeeOption({
    required this.id,
    required this.name,
  });

  factory _EmployeeOption.fromJson(Map<String, dynamic> json) {
    return _EmployeeOption(
      id: json['id'] is int
          ? json['id'] as int
          : int.tryParse(json['id']?.toString() ?? '') ?? 0,
      name: (json['name'] ?? '').toString().trim(),
    );
  }

  final int id;
  final String name;
}

class _PilihPenggantiSheet extends StatefulWidget {
  const _PilihPenggantiSheet({required this.employees, this.selectedId});

  final List<_EmployeeOption> employees;
  final int? selectedId;

  @override
  State<_PilihPenggantiSheet> createState() => _PilihPenggantiSheetState();
}

class _PilihPenggantiSheetState extends State<_PilihPenggantiSheet> {
  final TextEditingController _cari = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _cari.dispose();
    super.dispose();
  }

  List<_EmployeeOption> get _filtered {
    final String q = _query.trim().toLowerCase();
    if (q.isEmpty) return widget.employees;
    return widget.employees
        .where((_EmployeeOption e) => e.name.toLowerCase().contains(q))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final double inset = MediaQuery.of(context).viewInsets.bottom;
    final double tersedia = MediaQuery.sizeOf(context).height - inset;
    final List<_EmployeeOption> tampil = _filtered;
    return Padding(
      padding: EdgeInsets.only(bottom: inset),
      child: SizedBox(
        height: tersedia * 0.65,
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
                      'Pilih Karyawan Pengganti',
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
                  hintText: 'Cari nama karyawan...',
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
                        'Karyawan tidak ditemukan.',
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
                        final _EmployeeOption employee = tampil[index];
                        final bool selected = employee.id == widget.selectedId;
                        return ListTile(
                          leading: CircleAvatar(
                            backgroundColor:
                                AppColors.primary.withValues(alpha: 0.10),
                            child: Text(
                              employee.name.trim().isEmpty
                                  ? 'K'
                                  : employee.name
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
                            employee.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight:
                                  selected ? FontWeight.w800 : FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          trailing: selected
                              ? const Icon(
                                  Icons.check_circle_rounded,
                                  color: AppColors.primary,
                                  size: 20,
                                )
                              : null,
                          onTap: () => Navigator.of(context).pop(employee.id),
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