import 'dart:convert';

import 'package:flutter/material.dart';

import '../widgets/glass_app_bar.dart';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import '../services/app_session.dart';
import '../theme/app_theme.dart';
import '../utils/whatsapp_helper.dart';
import '../widgets/app_form_field.dart';
import '../widgets/app_toast.dart';
import '../widgets/app_text_field.dart';
import '../widgets/primary_button.dart';
import '../widgets/section_card.dart';

class _OrgOption {
  const _OrgOption({required this.id, required this.name, this.divisionId});
  final int id;
  final String name;
  final int? divisionId;
}

class TambahKaryawanScreen extends StatefulWidget {
  const TambahKaryawanScreen({super.key, this.httpClient});

  final http.Client? httpClient;

  @override
  State<TambahKaryawanScreen> createState() => _TambahKaryawanScreenState();
}

class _TambahKaryawanScreenState extends State<TambahKaryawanScreen> {
  final _formKey = GlobalKey<FormState>();
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _mobileNoController = TextEditingController();
  final _usernameController = TextEditingController();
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
  String? _gender;

  @override
  void initState() {
    super.initState();
    _fetchOrgOptions();
  }

  @override
  void dispose() {
    _ownedClient?.close();
    _firstNameController.dispose();
    _lastNameController.dispose();
    _emailController.dispose();
    _mobileNoController.dispose();
    _usernameController.dispose();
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

  String? _wajib(String? value, String label) {
    if (value == null || value.trim().isEmpty) return '$label wajib diisi';
    return null;
  }

  Future<void> _simpanKaryawan() async {
    if (!_formKey.currentState!.validate()) return;
    if (!mounted) return;
    setState(() => _isLoading = true);

    try {
      final String? token = await AppSession.resolveToken();
      final http.Response response = await _httpClient
          .post(
            ApiConfig.uri('tambah_karyawan.php'),
            headers: ApiConfig.authHeaders(token),
            body: jsonEncode(<String, dynamic>{
              'first_name': _firstNameController.text.trim(),
              'last_name': _lastNameController.text.trim(),
              'gender': _gender,
              'email': _emailController.text.trim(),
              'mobile_no': _mobileNoController.text.trim(),
              'status': '1',
              'user_name': _usernameController.text.trim(),
              'password': _passwordController.text,
              'divisi': _divisi,
              'departemen': _departemen,
              'jabatan': _jabatan,
              'posisi': _posisiController.text.trim(),
              'nik': _nikController.text.trim(),
              'tempat_lahir': _tempatLahirController.text.trim(),
              'tanggal_lahir': _tanggalLahirController.text.trim(),
              'alamat': _alamatController.text.trim(),
              'status_karyawan': _statusKaryawan,
              'tanggal_bergabung': _tanggalBergabungController.text.trim(),
              'no_ktp': _noKtpController.text.trim(),
              'npwp': _npwpController.text.trim(),
              'bpjs_kesehatan': _bpjsKesController.text.trim(),
              'bpjs_ketenagakerjaan': _bpjsTkController.text.trim(),
              'nama_bank': _bankController.text.trim(),
              'no_rekening': _noRekController.text.trim(),
              'kontak_darurat_nama': _kontakDaruratNamaController.text.trim(),
              'kontak_darurat_hp': _kontakDaruratHpController.text.trim(),
            }),
          )
          .timeout(ApiConfig.requestTimeout);

      if (!mounted) return;
      if (response.statusCode == 200 || response.statusCode == 201) {
        AppToast.success('Karyawan berhasil ditambahkan!');
        Navigator.pop(context);
        return;
      }
      AppToast.error(_pesanGagal(response));
    } catch (_) {
      if (!mounted) return;
      AppToast.error('Terjadi kesalahan koneksi ke server');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _pesanGagal(http.Response response) {
    try {
      final dynamic decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        final dynamic message = decoded['message'] ?? decoded['error'];
        if (message != null && message.toString().trim().isNotEmpty) {
          return message.toString().trim();
        }
      }
    } on FormatException {
      return 'Gagal menambah karyawan';
    }
    return 'Gagal menambah karyawan';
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
      appBar: const GlassAppBar(
        title: Text('Tambah Karyawan'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Masukkan data karyawan baru. Akun login akan otomatis dibuatkan '
                'dengan status aktif.',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
              ),
              const SizedBox(height: 20),
              SectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const FormSectionHeader(
                      title: 'Data Pribadi',
                      icon: Icons.person_outline_rounded,
                    ),
                    AppTextField(
                      label: 'Nama Depan',
                      hint: 'Masukkan nama depan',
                      controller: _firstNameController,
                      maxLength: 30,
                      prefixIcon: Icons.badge_outlined,
                      validator: (String? value) => _wajib(value, 'Nama Depan'),
                    ),
                    const SizedBox(height: 16),
                    AppTextField(
                      label: 'Nama Belakang',
                      hint: 'Masukkan nama belakang',
                      controller: _lastNameController,
                      maxLength: 30,
                      prefixIcon: Icons.badge_outlined,
                      validator: (String? value) => _wajib(value, 'Nama Belakang'),
                    ),
                    const SizedBox(height: 16),
                    AppFormDropdown<String>(
                      label: 'Jenis Kelamin',
                      value: _gender,
                      hint: 'Pilih jenis kelamin',
                      prefixIcon: Icons.wc_outlined,
                      items: const <DropdownMenuItem<String>>[
                        DropdownMenuItem<String>(
                          value: 'Male',
                          child: Text('Laki-laki'),
                        ),
                        DropdownMenuItem<String>(
                          value: 'Female',
                          child: Text('Perempuan'),
                        ),
                      ],
                      validator: (String? value) =>
                          value == null ? 'Jenis Kelamin wajib dipilih' : null,
                      onChanged: (String? value) =>
                          setState(() => _gender = value),
                    ),
                    const SizedBox(height: 16),
                    AppTextField(
                      label: 'Email',
                      hint: 'contoh: budi@perusahaan.com',
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      maxLength: 30,
                      prefixIcon: Icons.mail_outline_rounded,
                      validator: (String? value) => _wajib(value, 'Email'),
                    ),
                    const SizedBox(height: 16),
                    AppTextField(
                      label: 'No. HP (WhatsApp)',
                      hint: 'Contoh: 08123456789 atau 628123456789',
                      controller: _mobileNoController,
                      keyboardType: TextInputType.phone,
                      maxLength: 15,
                      prefixIcon: Icons.phone_outlined,
                      validator: WhatsAppHelper.validatePhone,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const FormSectionHeader(
                      title: 'Data Kepegawaian',
                      icon: Icons.work_outline_rounded,
                    ),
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
                      items: const <DropdownMenuItem<String>>[
                        DropdownMenuItem(value: 'Employee', child: Text('Employee')),
                        DropdownMenuItem(value: 'Staff', child: Text('Staff')),
                        DropdownMenuItem(value: 'Supervisor', child: Text('Supervisor')),
                        DropdownMenuItem(value: 'Manager', child: Text('Manager')),
                        DropdownMenuItem(value: 'Leader', child: Text('Leader')),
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
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const FormSectionHeader(
                      title: 'Akun Login',
                      icon: Icons.lock_outline_rounded,
                    ),
                    AppTextField(
                      label: 'Username (untuk Login)',
                      hint: 'Masukkan username',
                      controller: _usernameController,
                      maxLength: 30,
                      prefixIcon: Icons.person_outline_rounded,
                      validator: (String? value) => _wajib(value, 'Username'),
                    ),
                    const SizedBox(height: 16),
                    AppTextField(
                      label: 'Password',
                      hint: 'Masukkan password',
                      controller: _passwordController,
                      obscureText: true,
                      maxLength: 20,
                      prefixIcon: Icons.lock_outline_rounded,
                      validator: (String? value) => _wajib(value, 'Password'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              PrimaryButton(
                label: 'Simpan Karyawan',
                icon: Icons.save_rounded,
                isLoading: _isLoading,
                onPressed: _simpanKaryawan,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
