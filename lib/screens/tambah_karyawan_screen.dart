import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import '../services/app_session.dart';
import '../theme/app_theme.dart';
import '../utils/validators.dart';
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
  final _nikController = TextEditingController();
  final _tanggalLahirController = TextEditingController();
  final _tanggalBergabungController = TextEditingController();
  final _kontakDaruratNamaController = TextEditingController();
  final _kontakDaruratHpController = TextEditingController();

  String? _divisi;
  String? _departemen;
  String? _jabatan;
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
    _nikController.dispose();
    _tanggalLahirController.dispose();
    _tanggalBergabungController.dispose();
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
        raw = decoded['data'] ??
            decoded['divisions'] ??
            decoded['departments'] ??
            decoded['result'] ??
            decoded['items'];
      }
      if (raw is! List) return const <_OrgOption>[];
      final List<_OrgOption> out = <_OrgOption>[];
      for (final dynamic item in raw) {
        if (item is! Map) continue;
        final Map<String, dynamic> m = Map<String, dynamic>.from(item);
        final int id =
            _toInt(m['id'] ?? m['division_id'] ?? m['department_id']) ?? 0;
        final String name = _toText(m['name'] ??
            m['nama'] ??
            m['divisi'] ??
            m['departemen'] ??
            m['division'] ??
            m['department']);
        final int? divId = _toInt(m['division_id'] ?? m['divisi_id']);
        if (name.isNotEmpty) {
          out.add(_OrgOption(id: id, name: name, divisionId: divId));
        }
      }
      return out;
    } catch (_) {
      return const <_OrgOption>[];
    }
  }

  Future<void> _fetchOrgOptions() async {
    final List<List<_OrgOption>> res =
        await Future.wait(<Future<List<_OrgOption>>>[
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

  int? _idUntukNama(List<_OrgOption> options, String? name) {
    if (name == null || name.isEmpty) return null;
    for (final _OrgOption option in options) {
      if (option.name == name) return option.id > 0 ? option.id : null;
    }
    return null;
  }

  String? _wajib(String? value, String label) {
    if (value == null || value.trim().isEmpty) return '$label wajib diisi';
    return null;
  }

  Future<void> _pickTanggal(TextEditingController controller) async {
    final DateTime now = DateTime.now();
    final DateTime? current = DateTime.tryParse(controller.text.trim());
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: current ?? now,
      firstDate: DateTime(1950),
      lastDate: DateTime(now.year + 5),
    );
    if (picked == null) return;
    controller.text =
        '${picked.year.toString().padLeft(4, '0')}-'
        '${picked.month.toString().padLeft(2, '0')}-'
        '${picked.day.toString().padLeft(2, '0')}';
  }

  Future<void> _simpanKaryawan() async {
    if (!_formKey.currentState!.validate()) return;
    if (!mounted) return;
    setState(() => _isLoading = true);

    try {
      final String? token = await AppSession.resolveToken();
      final int? divisiId = _idUntukNama(_divisiOptions, _divisi);
      final int? departemenId = _idUntukNama(_departemenOptions, _departemen);
      final String nik = _nikController.text.trim();
      final String tanggalLahir = _tanggalLahirController.text.trim();
      final String tanggalBergabung = _tanggalBergabungController.text.trim();
      final String kontakNama = _kontakDaruratNamaController.text.trim();
      final String kontakHp = _kontakDaruratHpController.text.trim();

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
              'divisi': ?_divisi,
              'division': ?_divisi,
              'division_id': ?divisiId,
              'departemen': ?_departemen,
              'department': ?_departemen,
              'department_id': ?departemenId,
              'jabatan': ?_jabatan,
              'position_name': ?_jabatan,
              if (nik.isNotEmpty) 'nik': nik,
              if (tanggalLahir.isNotEmpty) 'birth_date': tanggalLahir,
              if (tanggalBergabung.isNotEmpty) 'join_date': tanggalBergabung,
              if (kontakNama.isNotEmpty) 'emergency_contact_name': kontakNama,
              if (kontakHp.isNotEmpty) 'emergency_contact_phone': kontakHp,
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
    final Set<String> names = <String>{
      ..._divisiOptions.map((_OrgOption e) => e.name),
    };
    if (_divisi != null && _divisi!.isNotEmpty) names.add(_divisi!);
    if (names.isEmpty) {
      names.addAll(const <String>[
        'Umum',
        'HR',
        'Finance',
        'Operasional',
        'IT',
      ]);
    }
    return names
        .map((String n) => DropdownMenuItem<String>(value: n, child: Text(n)))
        .toList();
  }

  List<DropdownMenuItem<String>> _departemenItems() {
    final Set<String> names = <String>{
      ..._departemenOptions.map((_OrgOption e) => e.name),
    };
    if (_departemen != null && _departemen!.isNotEmpty) {
      names.add(_departemen!);
    }
    if (names.isEmpty) {
      names.addAll(const <String>[
        'Umum',
        'HRD',
        'Keuangan',
        'Operasional',
        'IT',
      ]);
    }
    return names
        .map((String n) => DropdownMenuItem<String>(value: n, child: Text(n)))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const GlassAppBar(title: Text('Tambah Karyawan')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _buildHero(),
              const SizedBox(height: 18),
              _buildSection(
                nomor: '01',
                icon: Icons.person_outline_rounded,
                title: 'Data Pribadi',
                subtitle: 'Identitas dasar karyawan',
                children: <Widget>[
                  AppTextField(
                    label: 'Nama Depan',
                    hint: 'Masukkan nama depan',
                    controller: _firstNameController,
                    prefixIcon: Icons.badge_outlined,
                    validator: (String? value) => _wajib(value, 'Nama Depan'),
                  ),
                  const SizedBox(height: 14),
                  AppTextField(
                    label: 'Nama Belakang',
                    hint: 'Masukkan nama belakang',
                    controller: _lastNameController,
                    prefixIcon: Icons.badge_outlined,
                    validator: (String? value) => _wajib(value, 'Nama Belakang'),
                  ),
                  const SizedBox(height: 14),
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
                  const SizedBox(height: 14),
                  AppTextField(
                    label: 'Email',
                    hint: 'contoh: budi@perusahaan.com',
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    prefixIcon: Icons.mail_outline_rounded,
                    validator: AppValidators.email,
                  ),
                  const SizedBox(height: 14),
                  AppTextField(
                    label: 'No. HP (WhatsApp)',
                    hint: 'Contoh: 08123456789 atau 628123456789',
                    controller: _mobileNoController,
                    keyboardType: TextInputType.phone,
                    prefixIcon: Icons.phone_outlined,
                    validator: WhatsAppHelper.validatePhone,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _buildSection(
                nomor: '02',
                icon: Icons.work_outline_rounded,
                title: 'Data Kepegawaian',
                subtitle: 'Penempatan dan data pendukung',
                children: <Widget>[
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
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  const SizedBox(height: 14),
                  AppFormDropdown<String>(
                    label: 'Departemen',
                    value: _departemen,
                    hint: 'Pilih departemen',
                    prefixIcon: Icons.business_outlined,
                    items: _departemenItems(),
                    onChanged: _onDepartemenChanged,
                  ),
                  const SizedBox(height: 14),
                  AppFormDropdown<String>(
                    label: 'Jabatan',
                    value: _jabatan,
                    hint: 'Pilih jabatan (default: Employee)',
                    prefixIcon: Icons.badge_outlined,
                    items: const <DropdownMenuItem<String>>[
                      DropdownMenuItem(
                        value: 'Employee',
                        child: Text('Employee'),
                      ),
                      DropdownMenuItem(
                        value: 'Staff',
                        child: Text('Staff'),
                      ),
                      DropdownMenuItem(
                        value: 'Supervisor',
                        child: Text('Supervisor'),
                      ),
                      DropdownMenuItem(
                        value: 'Manager',
                        child: Text('Manager'),
                      ),
                      DropdownMenuItem(
                        value: 'Leader',
                        child: Text('Leader'),
                      ),
                    ],
                    onChanged: (String? v) => setState(() => _jabatan = v),
                  ),
                  const SizedBox(height: 14),
                  AppTextField(
                    label: 'NIK',
                    hint: 'Masukkan NIK karyawan',
                    controller: _nikController,
                    prefixIcon: Icons.numbers_rounded,
                  ),
                  const SizedBox(height: 14),
                  _buildDateField(
                    label: 'Tanggal Lahir',
                    controller: _tanggalLahirController,
                    icon: Icons.cake_outlined,
                  ),
                  const SizedBox(height: 14),
                  _buildDateField(
                    label: 'Tanggal Bergabung',
                    controller: _tanggalBergabungController,
                    icon: Icons.event_available_outlined,
                  ),
                  const SizedBox(height: 14),
                  AppTextField(
                    label: 'Nama Kontak Darurat',
                    hint: 'Masukkan nama kontak darurat',
                    controller: _kontakDaruratNamaController,
                    prefixIcon: Icons.contact_emergency_outlined,
                  ),
                  const SizedBox(height: 14),
                  AppTextField(
                    label: 'No. HP Kontak Darurat',
                    hint: 'Masukkan no. HP kontak darurat',
                    controller: _kontakDaruratHpController,
                    prefixIcon: Icons.phone_in_talk_outlined,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _buildSection(
                nomor: '03',
                icon: Icons.lock_outline_rounded,
                title: 'Akun Login',
                subtitle: 'Kredensial untuk masuk ke aplikasi',
                children: <Widget>[
                  AppTextField(
                    label: 'Username (untuk Login)',
                    hint: 'Masukkan username',
                    controller: _usernameController,
                    prefixIcon: Icons.person_outline_rounded,
                    validator: (String? value) => _wajib(value, 'Username'),
                  ),
                  const SizedBox(height: 14),
                  AppTextField(
                    label: 'Password',
                    hint: 'Masukkan password',
                    controller: _passwordController,
                    obscureText: true,
                    prefixIcon: Icons.lock_outline_rounded,
                    validator: (String? value) => _wajib(value, 'Password'),
                  ),
                ],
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

  Widget _buildHero() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: AppColors.primaryGradient,
        borderRadius: BorderRadius.circular(22),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.22),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(
              Icons.person_add_alt_1_rounded,
              color: Colors.white,
              size: 26,
            ),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Tambah Karyawan',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                SizedBox(height: 3),
                Text(
                  'Lengkapi data karyawan baru. Akun login dibuat otomatis dengan status aktif.',
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.4,
                    color: Colors.white70,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSection({
    required String nomor,
    required IconData icon,
    required String title,
    required String subtitle,
    required List<Widget> children,
  }) {
    return SectionCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.09),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, size: 19, color: AppColors.primary),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                nomor,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary.withValues(alpha: 0.18),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    );
  }

  Widget _buildDateField({
    required String label,
    required TextEditingController controller,
    required IconData icon,
  }) {
    return AppTextField(
      label: label,
      hint: 'Pilih tanggal',
      controller: controller,
      prefixIcon: icon,
      readOnly: true,
      onTap: () => _pickTanggal(controller),
    );
  }
}
