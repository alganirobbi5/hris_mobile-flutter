import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import '../services/app_session.dart';
import '../services/employee_service.dart';
import '../services/karyawan_service.dart';
import '../theme/app_theme.dart';
import '../utils/whatsapp_helper.dart';
import '../widgets/app_form_field.dart';
import '../widgets/app_toast.dart';
import '../widgets/app_text_field.dart';
import '../widgets/glass_app_bar.dart';
import '../widgets/primary_button.dart';
import '../widgets/section_card.dart';

class _OrgOption {
  const _OrgOption({required this.id, required this.name, this.divisionId});
  final int id;
  final String name;
  final int? divisionId;
}

class EditKaryawanScreen extends StatefulWidget {
  const EditKaryawanScreen({super.key, this.httpClient});

  final http.Client? httpClient;

  @override
  State<EditKaryawanScreen> createState() => _EditKaryawanScreenState();
}

class _EditKaryawanScreenState extends State<EditKaryawanScreen> {
  final _formKey = GlobalKey<FormState>();
  final _namaController = TextEditingController();
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _mobileController = TextEditingController();
  final _passwordController = TextEditingController();
  final _posisiController = TextEditingController();
  final _nikController = TextEditingController();
  final _tempatLahirController = TextEditingController();
  final _tanggalLahirController = TextEditingController();
  final _alamatController = TextEditingController();
  final _tanggalBergabungController = TextEditingController();
  final _noKtpController = TextEditingController();
  final _npwpController = TextEditingController();
  final _bpjsKesController = TextEditingController();
  final _bpjsTkController = TextEditingController();
  final _bankController = TextEditingController();
  final _noRekController = TextEditingController();
  final _kontakDaruratNamaController = TextEditingController();
  final _kontakDaruratHpController = TextEditingController();

  String? _divisi;
  String? _departemen;
  String? _jabatan;
  String? _statusKaryawan;
  bool _divisiOtomatis = false;

  List<_OrgOption> _divisiOptions = const <_OrgOption>[];
  List<_OrgOption> _departemenOptions = const <_OrgOption>[];

  http.Client? _ownedClient;

  http.Client get _httpClient {
    if (widget.httpClient != null) return widget.httpClient!;
    return _ownedClient ??= http.Client();
  }

  bool _isLoading = false;
  bool _isSaving = false;
  String? _error;
  String _status = '1';
  KaryawanItem? _selected;
  List<KaryawanItem> _karyawan = const <KaryawanItem>[];

  @override
  void initState() {
    super.initState();
    _fetchKaryawan();
    _fetchOrgOptions();
  }

  @override
  void dispose() {
    _ownedClient?.close();
    _namaController.dispose();
    _usernameController.dispose();
    _emailController.dispose();
    _mobileController.dispose();
    _passwordController.dispose();
    _posisiController.dispose();
    _nikController.dispose();
    _tempatLahirController.dispose();
    _tanggalLahirController.dispose();
    _alamatController.dispose();
    _tanggalBergabungController.dispose();
    _noKtpController.dispose();
    _npwpController.dispose();
    _bpjsKesController.dispose();
    _bpjsTkController.dispose();
    _bankController.dispose();
    _noRekController.dispose();
    _kontakDaruratNamaController.dispose();
    _kontakDaruratHpController.dispose();
    super.dispose();
  }

  int? _toInt(dynamic v) {
    if (v is int) return v;
    return int.tryParse(v?.toString().trim() ?? '');
  }

  String _toText(dynamic v) {
    if (v == null) return '';
    final String t = v.toString().trim();
    return t.toLowerCase() == 'null' ? '' : t;
  }

  Future<List<_OrgOption>> _fetchOptions(String endpoint) async {
    try {
      final String? token = await AppSession.resolveToken();
      final http.Response response = await _httpClient
          .get(ApiConfig.uri(endpoint), headers: ApiConfig.authHeaders(token))
          .timeout(const Duration(seconds: 20));
      if (response.statusCode != 200) return const <_OrgOption>[];
      final dynamic decoded = jsonDecode(response.body);
      dynamic raw = decoded;
      if (decoded is Map<String, dynamic>) {
        raw = decoded['data'] ?? decoded['divisions'] ?? decoded['departments'] ?? decoded['result'] ?? decoded['items'];
      }
      if (raw is! List) return const <_OrgOption>[];
      final List<_OrgOption> out = <_OrgOption>[];
      for (final dynamic item in raw) {
        if (item is! Map) continue;
        final Map<String, dynamic> m = Map<String, dynamic>.from(item);
        final int id = _toInt(m['id'] ?? m['division_id'] ?? m['department_id']) ?? 0;
        final String name = _toText(m['name'] ?? m['nama'] ?? m['divisi'] ?? m['departemen'] ?? m['division'] ?? m['department']);
        final int? divId = _toInt(m['division_id'] ?? m['divisi_id']);
        if (name.isNotEmpty) out.add(_OrgOption(id: id, name: name, divisionId: divId));
      }
      return out;
    } catch (_) {
      return const <_OrgOption>[];
    }
  }

  Future<void> _fetchOrgOptions() async {
    final List<List<_OrgOption>> res = await Future.wait(<Future<List<_OrgOption>>>[
      _fetchOptions('divisions.php'),
      _fetchOptions('departments.php'),
    ]);
    if (!mounted) return;
    setState(() {
      _divisiOptions = res[0];
      _departemenOptions = res[1];
    });
  }

  void _onDepartemenChanged(String? value) {
    setState(() {
      _departemen = value;
      _divisiOtomatis = false;
      if (value == null) return;
      _OrgOption? dep;
      for (final _OrgOption d in _departemenOptions) {
        if (d.name == value) {
          dep = d;
          break;
        }
      }
      final int? divId = dep?.divisionId;
      if (divId != null && divId > 0) {
        for (final _OrgOption div in _divisiOptions) {
          if (div.id == divId) {
            _divisi = div.name;
            _divisiOtomatis = true;
            break;
          }
        }
      }
    });
  }

  Future<void> _fetchKaryawan() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final List<KaryawanItem> hasil =
          await KaryawanService.fetchAll(client: _httpClient);
      if (!mounted) return;
      setState(() {
        _karyawan = hasil;
        _isLoading = false;
      });
    } on KaryawanServiceException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _isLoading = false;
      });
    }
  }

  Future<void> _pilihKaryawan() async {
    final KaryawanItem? hasil = await showModalBottomSheet<KaryawanItem>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      builder: (_) => _KaryawanPickerSheet(
        items: _karyawan,
        onToggleStatus: _toggleStatusCepat,
      ),
    );
    if (hasil == null || !mounted) return;
    setState(() {
      _selected = hasil;
      _namaController.text = hasil.namaLengkap;
      _usernameController.text = hasil.username;
      _emailController.text = hasil.email;
      _mobileController.text = hasil.mobileNo;
      _status = hasil.statusAktif ? '1' : '0';
      _passwordController.clear();
      _divisi = hasil.divisi.isNotEmpty ? hasil.divisi : null;
      _departemen = hasil.departemen.isNotEmpty ? hasil.departemen : null;
      final String jabatanVal = hasil.jabatan.isNotEmpty ? hasil.jabatan : hasil.displayJabatan;
      _jabatan = jabatanVal.isNotEmpty ? jabatanVal : 'Employee';
      _posisiController.text = hasil.posisi;
      _divisiOtomatis = false;
    });
  }

  String? _wajib(String? value, String label) {
    if (value == null || value.trim().isEmpty) return '$label wajib diisi';
    return null;
  }

  Future<void> _simpan() async {
    final KaryawanItem? karyawan = _selected;
    if (karyawan == null) {
      AppToast.error('Pilih karyawan terlebih dahulu.');
      return;
    }
    if (!_formKey.currentState!.validate()) return;
    if (!mounted) return;
    setState(() => _isSaving = true);
    try {
      final String pesan = await EmployeeService.update(
        id: karyawan.id,
        employeeId: karyawan.id,
        userId: karyawan.userId > 0 ? karyawan.userId : karyawan.id,
        namaLengkap: _namaController.text.trim(),
        username: _usernameController.text.trim(),
        email: _emailController.text.trim(),
        mobileNo: _mobileController.text.trim(),
        statusAktif: _status == '1',
        password: _passwordController.text,
        jabatan: _jabatan ?? 'Employee',
        posisi: _posisiController.text.trim(),
        divisi: _divisi ?? '',
        departemen: _departemen ?? '',
        client: _httpClient,
      );
      if (!mounted) return;
      AppToast.success(pesan);
    } on EmployeeServiceException catch (e) {
      if (mounted) AppToast.error(e.message);
    } catch (_) {
      if (mounted) AppToast.error('Terjadi kesalahan koneksi ke server');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<bool> _toggleStatusCepat(KaryawanItem item) async {
    final bool statusBaru = !item.statusAktif;
    try {
      await EmployeeService.update(
        id: item.id,
        employeeId: item.id,
        userId: item.userId > 0 ? item.userId : item.id,
        namaLengkap: item.namaLengkap,
        username: item.username,
        email: item.email,
        mobileNo: item.mobileNo,
        statusAktif: statusBaru,
        client: _httpClient,
      );
      if (!mounted) return statusBaru;
      setState(() {
        _karyawan = _karyawan
            .map(
              (KaryawanItem existing) => existing.id == item.id
                  ? existing.copyWith(statusAktif: statusBaru)
                  : existing,
            )
            .toList();
        if (_selected?.id == item.id) {
          _selected = _selected!.copyWith(statusAktif: statusBaru);
          _status = statusBaru ? '1' : '0';
        }
      });
      AppToast.success(
        statusBaru ? 'Akun karyawan diaktifkan' : 'Akun karyawan dinonaktifkan',
      );
      return true;
    } on EmployeeServiceException catch (e) {
      if (mounted) AppToast.error(e.message);
      return false;
    } catch (_) {
      if (mounted) AppToast.error('Gagal terhubung ke server');
      return false;
    }
  }

  List<DropdownMenuItem<String>> _divisiItems() {
    final Set<String> names = <String>{..._divisiOptions.map((_OrgOption e) => e.name)};
    if (_divisi != null && _divisi!.isNotEmpty) names.add(_divisi!);
    if (names.isEmpty) names.addAll(const <String>['Umum', 'HR', 'Finance', 'Operasional', 'IT']);
    return names.map((String n) => DropdownMenuItem<String>(value: n, child: Text(n))).toList();
  }

  List<DropdownMenuItem<String>> _departemenItems() {
    final Set<String> names = <String>{..._departemenOptions.map((_OrgOption e) => e.name)};
    if (_departemen != null && _departemen!.isNotEmpty) names.add(_departemen!);
    if (names.isEmpty) names.addAll(const <String>['Umum', 'HRD', 'Keuangan', 'Operasional', 'IT']);
    return names.map((String n) => DropdownMenuItem<String>(value: n, child: Text(n))).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const GlassAppBar(title: Text('Edit Karyawan')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              SectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    const FormSectionHeader(
                      title: 'Pilih Karyawan',
                      icon: Icons.person_search_rounded,
                    ),
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                _error!,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.danger,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: _fetchKaryawan,
                              child: const Text('Coba lagi'),
                            ),
                          ],
                        ),
                      ),
                    OutlinedButton.icon(
                      onPressed: _isLoading ? null : _pilihKaryawan,
                      icon: const Icon(Icons.search_rounded, size: 18),
                      label: const Text('Pilih Karyawan'),
                    ),
                    if (_selected != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Text(
                          'Terpilih: ${_selected!.username} • '
                          '${_selected!.namaLengkap}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    const FormSectionHeader(
                      title: 'Data Karyawan',
                      icon: Icons.person_outline_rounded,
                    ),
                    AppTextField(
                      label: 'Nama Lengkap',
                      hint: 'Masukkan nama lengkap',
                      controller: _namaController,
                      maxLength: 60,
                      prefixIcon: Icons.badge_outlined,
                      validator: (String? value) =>
                          _wajib(value, 'Nama Lengkap'),
                    ),
                    const SizedBox(height: 16),
                    AppTextField(
                      label: 'Username',
                      hint: 'Masukkan username',
                      controller: _usernameController,
                      maxLength: 30,
                      prefixIcon: Icons.person_outline_rounded,
                      validator: (String? value) => _wajib(value, 'Username'),
                    ),
                    const SizedBox(height: 16),
                    AppTextField(
                      label: 'Email',
                      hint: 'contoh: budi@perusahaan.com',
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      maxLength: 40,
                      prefixIcon: Icons.mail_outline_rounded,
                      validator: (String? value) => _wajib(value, 'Email'),
                    ),
                    const SizedBox(height: 16),
                    AppTextField(
                      label: 'No. HP (WhatsApp)',
                      hint: 'Contoh: 08123456789 atau 628123456789',
                      controller: _mobileController,
                      keyboardType: TextInputType.phone,
                      maxLength: 15,
                      prefixIcon: Icons.phone_outlined,
                      validator: WhatsAppHelper.validatePhone,
                    ),
                    const SizedBox(height: 16),
                    AppTextField(
                      label: 'Password Baru (Opsional)',
                      hint: 'Kosongkan jika tidak diubah',
                      controller: _passwordController,
                      obscureText: true,
                      maxLength: 20,
                      prefixIcon: Icons.lock_outline_rounded,
                      validator: (String? value) {
                        final String teks = value ?? '';
                        if (teks.isEmpty) return null;
                        if (teks.length < 6) {
                          return 'Password minimal 6 karakter';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    AppFormDropdown<String>(
                      label: 'Divisi',
                      value: _divisi,
                      hint: 'Pilih divisi',
                      prefixIcon: Icons.apartment_outlined,
                      items: _divisiItems(),
                      onChanged: (String? v) => setState(() {
                        _divisi = v;
                        _divisiOtomatis = false;
                      }),
                    ),
                    if (_divisiOtomatis)
                      const Padding(
                        padding: EdgeInsets.only(top: 6),
                        child: Text(
                          'Otomatis mengikuti divisi dari departemen terpilih',
                          style: TextStyle(fontSize: 11.5, color: AppColors.primary),
                        ),
                      ),
                    const SizedBox(height: 16),
                    AppFormDropdown<String>(
                      label: 'Departemen',
                      value: _departemen,
                      hint: 'Pilih departemen',
                      prefixIcon: Icons.business_outlined,
                      items: _departemenItems(),
                      onChanged: _onDepartemenChanged,
                    ),
                    const SizedBox(height: 16),
                    AppFormDropdown<String>(
                      label: 'Jabatan',
                      value: _jabatan,
                      hint: 'Pilih jabatan (default: Employee)',
                      prefixIcon: Icons.badge_outlined,
                      items: <DropdownMenuItem<String>>[
                        const DropdownMenuItem(value: 'Employee', child: Text('Employee')),
                        const DropdownMenuItem(value: 'Staff', child: Text('Staff')),
                        const DropdownMenuItem(value: 'Supervisor', child: Text('Supervisor')),
                        const DropdownMenuItem(value: 'Manager', child: Text('Manager')),
                        const DropdownMenuItem(value: 'Leader', child: Text('Leader')),
                        if (_jabatan != null &&
                            !const <String>['Employee', 'Staff', 'Supervisor', 'Manager', 'Leader']
                                .contains(_jabatan))
                          DropdownMenuItem(value: _jabatan, child: Text(_jabatan!)),
                      ],
                      onChanged: (String? v) => setState(() => _jabatan = v),
                    ),
                    const SizedBox(height: 16),
                    AppTextField(label: 'Nama Posisi', hint: 'Kosongkan untuk otomatis terisi Employee', controller: _posisiController, prefixIcon: Icons.work_outline_rounded),
                    const SizedBox(height: 16),
                    AppTextField(label: 'NIK', hint: 'Masukkan NIK', controller: _nikController, prefixIcon: Icons.numbers_rounded),
                    const SizedBox(height: 16),
                    AppTextField(label: 'Tempat Lahir', hint: 'Masukkan tempat lahir', controller: _tempatLahirController, prefixIcon: Icons.location_city_outlined),
                    const SizedBox(height: 16),
                    AppTextField(label: 'Tanggal Lahir', hint: 'YYYY-MM-DD', controller: _tanggalLahirController, prefixIcon: Icons.cake_outlined),
                    const SizedBox(height: 16),
                    AppTextField(label: 'Alamat Lengkap', hint: 'Masukkan alamat lengkap', controller: _alamatController, maxLines: 3, prefixIcon: Icons.home_outlined),
                    const SizedBox(height: 16),
                    AppFormDropdown<String>(
                      label: 'Status Karyawan',
                      value: _statusKaryawan,
                      hint: 'Pilih status karyawan',
                      prefixIcon: Icons.verified_user_outlined,
                      items: const <DropdownMenuItem<String>>[
                        DropdownMenuItem(value: 'PKWTT / Tetap', child: Text('PKWTT / Tetap')),
                        DropdownMenuItem(value: 'PKWT / Kontrak', child: Text('PKWT / Kontrak')),
                        DropdownMenuItem(value: 'Probation', child: Text('Probation')),
                        DropdownMenuItem(value: 'Magang', child: Text('Magang')),
                      ],
                      onChanged: (String? v) => setState(() => _statusKaryawan = v),
                    ),
                    const SizedBox(height: 16),
                    AppTextField(label: 'Tanggal Bergabung', hint: 'YYYY-MM-DD', controller: _tanggalBergabungController, prefixIcon: Icons.event_available_outlined),
                    const SizedBox(height: 16),
                    AppTextField(label: 'No. KTP', hint: 'Masukkan No. KTP', controller: _noKtpController, prefixIcon: Icons.credit_card_outlined),
                    const SizedBox(height: 16),
                    AppTextField(label: 'NPWP', hint: 'Masukkan NPWP', controller: _npwpController, prefixIcon: Icons.receipt_long_outlined),
                    const SizedBox(height: 16),
                    AppTextField(label: 'BPJS Kesehatan', hint: 'Masukkan BPJS Kesehatan', controller: _bpjsKesController, prefixIcon: Icons.health_and_safety_outlined),
                    const SizedBox(height: 16),
                    AppTextField(label: 'BPJS Ketenagakerjaan', hint: 'Masukkan BPJS Ketenagakerjaan', controller: _bpjsTkController, prefixIcon: Icons.work_history_outlined),
                    const SizedBox(height: 16),
                    AppTextField(label: 'Nama Bank', hint: 'Masukkan nama bank', controller: _bankController, prefixIcon: Icons.account_balance_outlined),
                    const SizedBox(height: 16),
                    AppTextField(label: 'No. Rekening', hint: 'Masukkan no. rekening', controller: _noRekController, prefixIcon: Icons.account_balance_wallet_outlined),
                    const SizedBox(height: 16),
                    AppTextField(label: 'Nama Kontak Darurat', hint: 'Masukkan nama kontak darurat', controller: _kontakDaruratNamaController, prefixIcon: Icons.contact_emergency_outlined),
                    const SizedBox(height: 16),
                    AppTextField(label: 'No. HP Kontak Darurat', hint: 'Masukkan no. HP kontak darurat', controller: _kontakDaruratHpController, prefixIcon: Icons.phone_in_talk_outlined),
                    const SizedBox(height: 16),
                    AppFormDropdown<String>(
                      label: 'Status Aktif',
                      value: _status,
                      hint: 'Pilih status',
                      prefixIcon: Icons.toggle_on_outlined,
                      items: const <DropdownMenuItem<String>>[
                        DropdownMenuItem<String>(
                          value: '1',
                          child: Text('Aktif'),
                        ),
                        DropdownMenuItem<String>(
                          value: '0',
                          child: Text('Nonaktif'),
                        ),
                      ],
                      onChanged: (String? value) =>
                          setState(() => _status = value ?? '1'),
                    ),
                  ],
                ),
              ),
              if (_selected != null && _selected!.mobileNo.isNotEmpty) ...<Widget>[
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  onPressed: () => WhatsAppHelper.openChat(
                    context,
                    phone: _selected!.mobileNo,
                    message: 'Halo ${_selected!.namaLengkap}, terkait data '
                        'karyawan Anda.',
                  ),
                  icon: const Icon(Icons.chat_bubble_outline, size: 18),
                  label: const Text('Chat WhatsApp'),
                ),
              ],
              const SizedBox(height: 24),
              PrimaryButton(
                label: 'Simpan Perubahan',
                icon: Icons.save_rounded,
                isLoading: _isSaving,
                onPressed: _simpan,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _KaryawanPickerSheet extends StatefulWidget {
  const _KaryawanPickerSheet({
    required this.items,
    required this.onToggleStatus,
  });

  final List<KaryawanItem> items;
  final Future<bool> Function(KaryawanItem item) onToggleStatus;

  @override
  State<_KaryawanPickerSheet> createState() => _KaryawanPickerSheetState();
}

class _KaryawanPickerSheetState extends State<_KaryawanPickerSheet> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  late List<KaryawanItem> _items;
  final Set<int> _processing = <int>{};

  @override
  void initState() {
    super.initState();
    _items = List<KaryawanItem>.from(widget.items);
  }

  Future<void> _toggle(KaryawanItem item) async {
    if (_processing.contains(item.id)) return;
    setState(() => _processing.add(item.id));
    final bool berhasil = await widget.onToggleStatus(item);
    if (!mounted) return;
    if (berhasil) {
      setState(() {
        final int index = _items.indexWhere(
          (KaryawanItem existing) => existing.id == item.id,
        );
        if (index >= 0) {
          _items[index] = _items[index].copyWith(
            statusAktif: !item.statusAktif,
          );
        }
      });
    }
    setState(() => _processing.remove(item.id));
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<KaryawanItem> get _filtered {
    final String keyword = _query.trim().toLowerCase();
    if (keyword.isEmpty) return _items;
    return _items
        .where(
          (KaryawanItem item) =>
              item.username.toLowerCase().contains(keyword) ||
              item.namaLengkap.toLowerCase().contains(keyword),
        )
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final List<KaryawanItem> tampil = _filtered;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.78,
        ),
        child: Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 12,
            bottom: MediaQuery.of(context).viewInsets.bottom + 16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Pilih Karyawan',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Ketuk nama untuk edit, ikon kanan untuk aktif/nonaktif',
                style: TextStyle(
                  fontSize: 12.5,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _searchController,
                onChanged: (String value) => setState(() => _query = value),
                decoration: InputDecoration(
                  hintText: 'Cari username atau nama karyawan...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Bersihkan pencarian',
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _query = '');
                          },
                          icon: const Icon(Icons.close_rounded),
                        ),
                ),
              ),
              const SizedBox(height: 8),
              Flexible(
                child: tampil.isEmpty
                    ? const Padding(
                        padding: EdgeInsets.symmetric(vertical: 28),
                        child: Center(
                          child: Text(
                            'Tidak ada karyawan yang cocok',
                            style: TextStyle(
                              fontSize: 13,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      )
                    : ListView.builder(
                        itemCount: tampil.length,
                        itemBuilder: (BuildContext context, int index) {
                          final KaryawanItem item = tampil[index];
                          return ListTile(
                            onTap: () => Navigator.of(context).pop(item),
                            title: Text(
                              item.username.isEmpty
                                  ? 'Karyawan'
                                  : item.username,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            subtitle: Text(item.namaLengkap),
                            trailing: _processing.contains(item.id)
                                ? const Padding(
                                    padding: EdgeInsets.all(12),
                                    child: SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    ),
                                  )
                                : IconButton(
                                    tooltip: item.statusAktif
                                        ? 'Nonaktifkan akun'
                                        : 'Aktifkan akun',
                                    icon: Icon(
                                      item.statusAktif
                                          ? Icons.person_off_outlined
                                          : Icons.person_outline_rounded,
                                      color: item.statusAktif
                                          ? AppColors.danger
                                          : AppColors.success,
                                    ),
                                    onPressed: () => _toggle(item),
                                  ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
