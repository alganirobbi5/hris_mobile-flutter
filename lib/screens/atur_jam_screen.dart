import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import '../services/app_session.dart';
import '../theme/app_theme.dart';
import '../widgets/app_text_field.dart';
import '../widgets/app_toast.dart';
import '../widgets/glass_app_bar.dart';
import '../widgets/primary_button.dart';
import '../widgets/section_card.dart';

class AturJamScreen extends StatefulWidget {
  const AturJamScreen({super.key});

  @override
  State<AturJamScreen> createState() => _AturJamScreenState();
}

class _AturJamScreenState extends State<AturJamScreen> {
  static const List<String> _namaHari = <String>[
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
    'Minggu',
  ];

  static String get _updateJamUrl =>
      '${ApiConfig.baseUrl}/update_jam_kerja.php';

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _jamMasukController = TextEditingController();
  final TextEditingController _jamKeluarController = TextEditingController();
  final TextEditingController _cariKaryawanController = TextEditingController();
  String _cariKaryawan = '';

  bool _isLoading = false;
  bool _isLoadingShift = true;
  List<Map<String, dynamic>> _shifts = const <Map<String, dynamic>>[];
  List<Map<String, dynamic>> _employees = const <Map<String, dynamic>>[];

  @override
  void initState() {
    super.initState();
    _fetchShift();
  }

  @override
  void dispose() {
    _jamMasukController.dispose();
    _jamKeluarController.dispose();
    _cariKaryawanController.dispose();
    super.dispose();
  }

  TimeOfDay? _parseJam(String value) {
    final RegExpMatch? match =
        RegExp(r'^([01]?\d|2[0-3]):([0-5]\d)$').firstMatch(value.trim());
    if (match == null) return null;
    return TimeOfDay(
      hour: int.parse(match.group(1)!),
      minute: int.parse(match.group(2)!),
    );
  }

  String? _validasiJam(String? value) {
    if (value == null || value.trim().isEmpty) return 'Jam wajib diisi';
    if (_parseJam(value) == null) return 'Format jam harus HH:MM';
    return null;
  }

  Future<void> _pilihJam(TextEditingController controller) async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime:
          _parseJam(controller.text) ?? const TimeOfDay(hour: 8, minute: 0),
      builder: (BuildContext context, Widget? child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
          child: child!,
        );
      },
    );
    if (picked == null) return;
    controller.text =
        '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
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

  Future<void> _simpanJamKerja() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    if (_isLoading) return;
    setState(() => _isLoading = true);
    try {
      final http.Response response = await http
          .post(
            Uri.parse(_updateJamUrl),
            headers: ApiConfig.authHeaders(await AppSession.resolveToken()),
            body: jsonEncode(<String, String>{
              'jam_masuk': _jamMasukController.text.trim(),
              'jam_keluar': _jamKeluarController.text.trim(),
            }),
          )
          .timeout(const Duration(seconds: 30));
      if (!mounted) return;
      if (response.statusCode == 200 || response.statusCode == 201) {
        AppToast.success('Jam kerja berhasil diubah');
        Navigator.of(context).pop(true);
      } else {
        AppToast.error(
          _apiErrorMessage(response, 'Gagal mengubah jam kerja.'),
        );
      }
    } catch (_) {
      if (!mounted) return;
      AppToast.error('Terjadi kesalahan koneksi ke server');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _fetchShift() async {
    if (!mounted) return;
    setState(() => _isLoadingShift = true);
    try {
      final http.Response response = await http
          .get(
            ApiConfig.uri('shifts.php'),
            headers: ApiConfig.authHeaders(await AppSession.resolveToken()),
          )
          .timeout(const Duration(seconds: 20));
      final dynamic decoded = jsonDecode(response.body);
      if (!mounted) return;
      if (response.statusCode == 200 && decoded is Map<String, dynamic>) {
        final dynamic rawShifts = decoded['shifts'];
        final dynamic rawEmployees = decoded['employees'];
        setState(() {
          _shifts = rawShifts is List
              ? rawShifts
                  .whereType<Map>()
                  .map((Map e) => Map<String, dynamic>.from(e))
                  .toList()
              : const <Map<String, dynamic>>[];
          _employees = rawEmployees is List
              ? rawEmployees
                  .whereType<Map>()
                  .map((Map e) => Map<String, dynamic>.from(e))
                  .toList()
              : const <Map<String, dynamic>>[];
          _isLoadingShift = false;
        });
      } else {
        if (!mounted) return;
        setState(() => _isLoadingShift = false);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoadingShift = false);
    }
  }

  Future<bool> _postShift(Map<String, dynamic> body) async {
    try {
      final http.Response response = await http
          .post(
            ApiConfig.uri('shifts.php'),
            headers: ApiConfig.authHeaders(await AppSession.resolveToken()),
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 20));
      if (response.statusCode == 200) {
        await _fetchShift();
        return true;
      }
      if (mounted) {
        AppToast.error(
          _apiErrorMessage(response, 'Gagal menyimpan pengaturan shift.'),
        );
      }
    } catch (_) {
      if (mounted) AppToast.error('Gagal terhubung ke server.');
    }
    return false;
  }

  String _hariLabel(List<int> days) {
    if (days.isEmpty) return 'Setiap hari';
    return days
        .where((int d) => d >= 1 && d <= 7)
        .map((int d) => _namaHari[d - 1])
        .join(', ');
  }

  List<int> _hariDari(dynamic value) {
    if (value is List) {
      return value
          .map((dynamic e) => int.tryParse(e.toString()) ?? 0)
          .where((int d) => d >= 1 && d <= 7)
          .toList();
    }
    return const <int>[];
  }

  Future<void> _dialogShift({Map<String, dynamic>? shift}) async {
    final TextEditingController nama = TextEditingController(
      text: shift?['name']?.toString() ?? '',
    );
    final TextEditingController masuk = TextEditingController(
      text: shift?['jam_masuk']?.toString() ?? '',
    );
    final TextEditingController keluar = TextEditingController(
      text: shift?['jam_keluar']?.toString() ?? '',
    );
    Set<int> hari = _hariDari(shift?['work_days']).toSet();

    final bool? simpan = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, StateSetter setDialog) {
          return AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Text(shift == null ? 'Tambah Shift' : 'Edit Shift'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  TextField(
                    controller: nama,
                    decoration: const InputDecoration(labelText: 'Nama Shift'),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: TextField(
                          controller: masuk,
                          readOnly: true,
                          onTap: () => _pilihJam(masuk),
                          decoration: const InputDecoration(
                            labelText: 'Jam Masuk',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: keluar,
                          readOnly: true,
                          onTap: () => _pilihJam(keluar),
                          decoration: const InputDecoration(
                            labelText: 'Jam Keluar',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Hari kerja shift',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: <Widget>[
                      for (int i = 1; i <= 7; i++)
                        FilterChip(
                          label: Text(_namaHari[i - 1]),
                          selected: hari.contains(i),
                          onSelected: (bool selected) => setDialog(() {
                            if (selected) {
                              hari.add(i);
                            } else {
                              hari.remove(i);
                            }
                          }),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Batal'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Simpan'),
              ),
            ],
          );
        },
      ),
    );
    if (simpan != true || !mounted) return;
    if (nama.text.trim().isEmpty ||
        _parseJam(masuk.text) == null ||
        _parseJam(keluar.text) == null) {
      AppToast.warning('Nama dan jam shift wajib diisi dengan benar.');
      return;
    }
    final List<int> hariUrut = hari.toList()..sort();
    final bool ok = await _postShift(<String, dynamic>{
      'action': 'save_shift',
      if (shift != null && shift['id'] != null) 'id': shift['id'],
      'name': nama.text.trim(),
      'jam_masuk': masuk.text.trim(),
      'jam_keluar': keluar.text.trim(),
      'work_days': hariUrut,
    });
    if (ok && mounted) AppToast.success('Shift tersimpan.');
  }

  Future<void> _hapusShift(Map<String, dynamic> shift) async {
    final bool? yakin = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Hapus Shift?'),
        content: Text('Shift "${shift['name']}" akan dihapus.'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (yakin != true) return;
    await _postShift(<String, dynamic>{
      'action': 'delete_shift',
      'id': shift['id'],
    });
  }

  Future<void> _dialogKaryawan(Map<String, dynamic> employee) async {
    final List<Map<String, dynamic>> shiftOptions = _shifts;
    int? shiftId = employee['shift_id'] is num
        ? (employee['shift_id'] as num).toInt()
        : null;
    Set<int> hari = _hariDari(employee['work_days']).toSet();
    final int employeeId =
        employee['employee_id'] is num ? (employee['employee_id'] as num).toInt() : 0;

    final bool? simpan = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, StateSetter setDialog) {
          return AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Text('${employee['nama'] ?? 'Karyawan'}'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  DropdownButtonFormField<int?>(
                    initialValue: shiftId,
                    decoration:
                        const InputDecoration(labelText: 'Shift Kerja'),
                    items: <DropdownMenuItem<int?>>[
                      const DropdownMenuItem<int?>(
                        value: null,
                        child: Text('Tanpa Shift (Jam Normal)'),
                      ),
                      for (final Map<String, dynamic> shift in shiftOptions)
                        DropdownMenuItem<int?>(
                          value: shift['id'] is num
                              ? (shift['id'] as num).toInt()
                              : null,
                          child: Text(
                            '${shift['name']} (${shift['jam_masuk']} - ${shift['jam_keluar']})',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (int? value) => setDialog(() => shiftId = value),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Hari kerja karyawan',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: <Widget>[
                      for (int i = 1; i <= 7; i++)
                        FilterChip(
                          label: Text(_namaHari[i - 1]),
                          selected: hari.contains(i),
                          onSelected: (bool selected) => setDialog(() {
                            if (selected) {
                              hari.add(i);
                            } else {
                              hari.remove(i);
                            }
                          }),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Batal'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Simpan'),
              ),
            ],
          );
        },
      ),
    );
    if (simpan != true || employeeId <= 0) return;
    final List<int> hariUrut = hari.toList()..sort();
    final bool okShift = await _postShift(<String, dynamic>{
      'action': 'assign_shift',
      'shift_id': shiftId ?? 0,
      'employee_ids': <int>[employeeId],
    });
    final bool okHari = await _postShift(<String, dynamic>{
      'action': 'set_work_days',
      'employee_ids': <int>[employeeId],
      'work_days': hariUrut,
    });
    if (okShift && okHari && mounted) {
      AppToast.success('Pengaturan karyawan tersimpan.');
    }
  }

  Widget _buildShiftSection() {
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Expanded(
                child: Text(
                  'Shift Kerja',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: () => _dialogShift(),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Tambah'),
              ),
            ],
          ),
          const SizedBox(height: 4),
          if (_isLoadingShift)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            )
          else if (_shifts.isEmpty)
            const Text(
              'Belum ada shift. Karyawan memakai jam kerja normal.',
              style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
            )
          else
            for (final Map<String, dynamic> shift in _shifts)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
                  decoration: BoxDecoration(
                    color: AppColors.field,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              shift['name']?.toString() ?? 'Shift',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              '${shift['jam_masuk']} - ${shift['jam_keluar']} • ${_hariLabel(_hariDari(shift['work_days']))}',
                              style: const TextStyle(
                                fontSize: 10.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Edit shift',
                        onPressed: () => _dialogShift(shift: shift),
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        visualDensity: VisualDensity.compact,
                      ),
                      IconButton(
                        tooltip: 'Hapus shift',
                        onPressed: () => _hapusShift(shift),
                        icon: const Icon(Icons.delete_outline_rounded, size: 18),
                        color: AppColors.danger,
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }

  Widget _buildKaryawanSection() {
    if (_isLoadingShift) return const SizedBox.shrink();
    final String keyword = _cariKaryawan.trim().toLowerCase();
    final List<Map<String, dynamic>> tampil = keyword.isEmpty
        ? _employees
        : _employees
            .where(
              (Map<String, dynamic> e) =>
                  (e['nama'] ?? '').toString().toLowerCase().contains(keyword),
            )
            .toList();
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            'Hari Kerja & Shift Karyawan',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          const Text(
            'Tanpa shift berarti memakai jam kerja normal.',
            style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _cariKaryawanController,
            onChanged: (String value) => setState(() => _cariKaryawan = value),
            decoration: InputDecoration(
              hintText: 'Cari nama karyawan...',
              prefixIcon: const Icon(Icons.search_rounded, size: 20),
              suffixIcon: _cariKaryawan.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Bersihkan pencarian',
                      onPressed: () {
                        _cariKaryawanController.clear();
                        setState(() => _cariKaryawan = '');
                      },
                      icon: const Icon(Icons.close_rounded),
                    ),
              filled: true,
              fillColor: AppColors.field,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 8),
          if (tampil.isEmpty)
            Text(
              _employees.isEmpty
                  ? 'Belum ada data karyawan.'
                  : 'Karyawan tidak ditemukan.',
              style: const TextStyle(
                fontSize: 11.5,
                color: AppColors.textSecondary,
              ),
            )
          else
            for (final Map<String, dynamic> employee in tampil)
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(
                  employee['nama']?.toString() ?? 'Karyawan',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  '${(employee['shift_name'] ?? '').toString().isEmpty ? 'Normal' : employee['shift_name']} • ${_hariLabel(_hariDari(employee['work_days']))}',
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: AppColors.textSecondary,
                  ),
                ),
                trailing: IconButton(
                  tooltip: 'Atur shift & hari kerja',
                  onPressed: () => _dialogKaryawan(employee),
                  icon: const Icon(Icons.tune_rounded, size: 19),
                ),
              ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const GlassAppBar(title: Text('Regulasi Hari & Jam Kerja')),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text(
                  'Atur jam masuk dan jam keluar perusahaan. Format waktu '
                  'menggunakan 24 jam (HH:MM).',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 20),
                SectionCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      AppTextField(
                        label: 'Jam Masuk',
                        hint: 'HH:MM',
                        controller: _jamMasukController,
                        prefixIcon: Icons.login_rounded,
                        readOnly: true,
                        onTap: () => _pilihJam(_jamMasukController),
                        validator: _validasiJam,
                      ),
                      const SizedBox(height: 16),
                      AppTextField(
                        label: 'Jam Keluar',
                        hint: 'HH:MM',
                        controller: _jamKeluarController,
                        prefixIcon: Icons.logout_rounded,
                        readOnly: true,
                        onTap: () => _pilihJam(_jamKeluarController),
                        validator: _validasiJam,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Icon(
                      Icons.info_outline_rounded,
                      size: 15,
                      color: AppColors.textSecondary,
                    ),
                    SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Ketuk kolom jam untuk memilih waktu. Jam normal '
                        'berlaku untuk karyawan tanpa shift.',
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.4,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                PrimaryButton(
                  label: _isLoading ? 'Menyimpan...' : 'Simpan Jam Normal',
                  icon: Icons.save_rounded,
                  isLoading: _isLoading,
                  onPressed: _isLoading ? null : _simpanJamKerja,
                ),
                const SizedBox(height: 20),
                _buildShiftSection(),
                const SizedBox(height: 14),
                _buildKaryawanSection(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
