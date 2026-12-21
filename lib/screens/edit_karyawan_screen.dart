import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

import '../config/api_config.dart';
import '../config/avatar_catalog.dart';
import '../services/app_session.dart';
import '../services/avatar_service.dart';
import '../services/employee_service.dart';
import '../services/karyawan_service.dart';
import '../theme/app_theme.dart';
import '../utils/avatar_image.dart';
import '../utils/validators.dart';
import '../utils/whatsapp_helper.dart';
import '../widgets/app_form_field.dart';
import '../widgets/app_toast.dart';
import '../widgets/app_text_field.dart';
import '../widgets/avatar_picker_sheet.dart';
import '../widgets/glass_app_bar.dart';
import '../widgets/primary_button.dart';
import '../widgets/section_card.dart';

class _OrgOption {
  const _OrgOption({
    required this.id,
    required this.name,
    this.divisionId,
    this.divisionIds = const <int>[],
  });
  final int id;
  final String name;
  final int? divisionId;
  final List<int> divisionIds;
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
  final _nikController = TextEditingController();
  final _tanggalLahirController = TextEditingController();

  String? _divisi;
  String? _departemen;
  String? _jabatan;
  bool _departemenOtomatis = false;

  List<_OrgOption> _divisiOptions = const <_OrgOption>[];
  List<_OrgOption> _departemenOptions = const <_OrgOption>[];
  List<_OrgOption> _jabatanOptions = const <_OrgOption>[];

  http.Client? _ownedClient;

  http.Client get _httpClient {
    if (widget.httpClient != null) return widget.httpClient!;
    return _ownedClient ??= http.Client();
  }

  bool _isLoading = false;
  bool _isSaving = false;
  bool _isUploadingAvatar = false;
  String? _error;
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
    _nikController.dispose();
    _tanggalLahirController.dispose();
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
        final List<int> divIds = <int>[];
        final dynamic rawDivIds = m['division_ids'] ?? m['divisi_ids'];
        if (rawDivIds is List) {
          for (final dynamic value in rawDivIds) {
            final int? parsed = _toInt(value);
            if (parsed != null && parsed > 0 && !divIds.contains(parsed)) {
              divIds.add(parsed);
            }
          }
        }
        if (divId != null && divId > 0 && !divIds.contains(divId)) {
          divIds.add(divId);
        }
        if (name.isNotEmpty) {
          out.add(
            _OrgOption(
              id: id,
              name: name,
              divisionId: divId,
              divisionIds: divIds,
            ),
          );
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
      _fetchOptions('designations.php'),
    ]);
    if (!mounted) return;
    setState(() {
      _divisiOptions = res[0];
      _departemenOptions = res[1];
      _jabatanOptions = res[2];
    });
  }

  void _onDivisiChanged(String? value) {
    setState(() {
      _divisi = value;
      _departemen = null;
      _departemenOtomatis = false;
      if (value == null) return;
      final List<_OrgOption> tersedia = _departemenTersedia();
      if (tersedia.length == 1) {
        _departemen = tersedia.first.name;
        _departemenOtomatis = true;
      }
    });
  }

  /// Departemen yang berada di bawah divisi terpilih.
  List<_OrgOption> _departemenTersedia() {
    final String? divisi = _divisi;
    if (divisi == null || divisi.trim().isEmpty) {
      return const <_OrgOption>[];
    }
    _OrgOption? dipilih;
    for (final _OrgOption d in _divisiOptions) {
      if (d.name == divisi) {
        dipilih = d;
        break;
      }
    }
    if (dipilih == null) return const <_OrgOption>[];
    final int divisiId = dipilih.id;
    return _departemenOptions
        .where(
          (_OrgOption dep) =>
              dep.divisionIds.contains(divisiId) || dep.divisionId == divisiId,
        )
        .toList();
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
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => _KaryawanPickerSheet(
        items: _karyawan
            .where((KaryawanItem item) => item.statusAktif)
            .toList(),
      ),
    );
    if (hasil == null || !mounted) return;
    setState(() {
      _selected = hasil;
      _namaController.text = hasil.namaLengkap;
      _usernameController.text = hasil.username;
      _emailController.text = hasil.email;
      _mobileController.text = hasil.mobileNo;
      _passwordController.clear();
      _divisi = hasil.divisi.isNotEmpty ? hasil.divisi : null;
      _departemen = hasil.departemen.isNotEmpty ? hasil.departemen : null;
      final String jabatanVal =
          hasil.jabatan.isNotEmpty ? hasil.jabatan : hasil.displayJabatan;
      _jabatan = jabatanVal.isNotEmpty ? jabatanVal : 'Employee';
      _nikController.text = hasil.nik;
      _tanggalLahirController.text = hasil.birthDate;
      _departemenOtomatis = false;
    });
  }

  Future<void> _ubahFotoProfil() async {
    final KaryawanItem? karyawan = _selected;
    if (karyawan == null || _isUploadingAvatar) return;

    final String? pilihan = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext sheetContext) {
        return SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const SizedBox(height: 10),
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const ListTile(
                title: Text(
                  'Ubah Foto Profil',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                subtitle: Text('Foto tersimpan pada akun karyawan ini.'),
              ),
              ListTile(
                leading: const Icon(
                  Icons.face_retouching_natural_outlined,
                  color: AppColors.primary,
                ),
                title: const Text('Pilih Avatar'),
                subtitle: const Text('Koleksi avatar bawaan aplikasi'),
                onTap: () => Navigator.of(sheetContext).pop('avatar'),
              ),
              ListTile(
                leading: const Icon(
                  Icons.photo_camera_outlined,
                  color: AppColors.primary,
                ),
                title: const Text('Kamera'),
                onTap: () => Navigator.of(sheetContext).pop('camera'),
              ),
              ListTile(
                leading: const Icon(
                  Icons.photo_library_outlined,
                  color: AppColors.primary,
                ),
                title: const Text('Galeri'),
                onTap: () => Navigator.of(sheetContext).pop('gallery'),
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
    if (pilihan == null || !mounted) return;

    if (pilihan == 'avatar') {
      final String? avatarId = await showAvatarPicker(context);
      if (avatarId == null || avatarId.isEmpty || !mounted) return;
      final ProfileAvatarEntry? entry = ProfileAvatarCatalog.byId(avatarId);
      if (entry == null) return;
      final ByteData asset = await rootBundle.load(entry.assetPath);
      await _unggahAvatar(
        karyawan,
        bytes: asset.buffer.asUint8List(asset.offsetInBytes, asset.lengthInBytes),
        filename: entry.assetPath.split('/').last,
        mimeType: 'image/png',
      );
      return;
    }

    final ImageSource sumber =
        pilihan == 'camera' ? ImageSource.camera : ImageSource.gallery;
    XFile? foto;
    try {
      foto = await ImagePicker().pickImage(
        source: sumber,
        imageQuality: 85,
        maxWidth: 1200,
        maxHeight: 1200,
      );
    } catch (_) {
      if (mounted) AppToast.error('Tidak dapat membuka kamera/galeri.');
      return;
    }
    if (foto == null || !mounted) return;

    await _unggahAvatar(
      karyawan,
      bytes: await foto.readAsBytes(),
      filename: foto.name,
      mimeType: foto.mimeType,
    );
  }

  Future<void> _unggahAvatar(
    KaryawanItem karyawan, {
    required List<int> bytes,
    required String filename,
    String? mimeType,
  }) async {
    setState(() => _isUploadingAvatar = true);
    try {
      final String avatar = await AvatarService.upload(
        employeeId: karyawan.id,
        username: karyawan.username,
        bytes: bytes,
        filename: filename,
        mimeType: mimeType,
        client: _httpClient,
      );
      if (!mounted) return;
      final KaryawanItem diperbarui = karyawan.copyWith(avatar: avatar);
      setState(() {
        _selected = diperbarui;
        _karyawan = _karyawan
            .map(
              (KaryawanItem item) =>
                  item.id == diperbarui.id ? diperbarui : item,
            )
            .toList();
      });
      AppToast.success('Foto profil berhasil diperbarui.');
    } on AvatarServiceException catch (e) {
      if (mounted) AppToast.error(e.message);
    } catch (_) {
      if (mounted) AppToast.error('Gagal memperbarui foto profil.');
    } finally {
      if (mounted) setState(() => _isUploadingAvatar = false);
    }
  }

  Future<void> _pickTanggalLahir() async {
    final DateTime now = DateTime.now();
    final DateTime? current = DateTime.tryParse(_tanggalLahirController.text.trim());
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: current ?? now,
      firstDate: DateTime(1950),
      lastDate: now,
    );
    if (picked == null) return;
    _tanggalLahirController.text =
        '${picked.year.toString().padLeft(4, '0')}-'
        '${picked.month.toString().padLeft(2, '0')}-'
        '${picked.day.toString().padLeft(2, '0')}';
  }

  String? _wajib(String? value, String label) {
    if (value == null || value.trim().isEmpty) return '$label wajib diisi';
    return null;
  }

  /// ID master data dari nama yang dipilih di dropdown. Null bila tidak ada
  /// pasangan yang cocok, supaya field lama di server tidak ikut terhapus.
  int? _idDariNama(List<_OrgOption> options, String? name) {
    final String target = (name ?? '').trim().toLowerCase();
    if (target.isEmpty) return null;
    for (final _OrgOption option in options) {
      if (option.name.trim().toLowerCase() == target && option.id > 0) {
        return option.id;
      }
    }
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
        statusAktif: karyawan.statusAktif,
        password: _passwordController.text,
        jabatan: _jabatan,
        divisi: _divisi ?? '',
        departemen: _departemen ?? '',
        divisionId: _idDariNama(_divisiOptions, _divisi),
        departmentId: _idDariNama(_departemenOptions, _departemen),
        designationId: _idDariNama(_jabatanOptions, _jabatan),
        positionName: _jabatan,
        nik: _nikController.text.trim(),
        tanggalLahir: _tanggalLahirController.text.trim(),
        client: _httpClient,
      );
      if (!mounted) return;
      AppToast.success(pesan);
      await _fetchKaryawan();
    } on EmployeeServiceException catch (e) {
      if (mounted) AppToast.error(e.message);
    } catch (_) {
      if (mounted) AppToast.error('Terjadi kesalahan koneksi ke server');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  List<DropdownMenuItem<String>> _divisiItems() {
    final Set<String> names = <String>{
      ..._divisiOptions.map((_OrgOption e) => e.name),
    };
    if (_divisi != null && _divisi!.isNotEmpty) names.add(_divisi!);
    return names
        .map((String n) => DropdownMenuItem<String>(value: n, child: Text(n)))
        .toList();
  }

  List<DropdownMenuItem<String>> _departemenItems() {
    final Set<String> names = <String>{
      ..._departemenTersedia().map((_OrgOption e) => e.name),
    };
    if (_departemen != null && _departemen!.isNotEmpty) {
      names.add(_departemen!);
    }
    if (names.isEmpty && _divisi == null) {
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

  List<DropdownMenuItem<String>> _jabatanItems() {
    final Set<String> values = <String>{
      ..._jabatanOptions.map((_OrgOption e) => e.name),
      'Employee',
      'Staff',
      'Supervisor',
      'Manager',
      'Leader',
    };
    final String current = (_jabatan ?? '').trim();
    if (current.isNotEmpty) values.add(current);
    return values
        .map((String v) => DropdownMenuItem<String>(value: v, child: Text(v)))
        .toList();
  }

  String _initials(String name) {
    final List<String> parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((String p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) + parts.last.substring(0, 1))
        .toUpperCase();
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
              _buildPickerCard(),
              const SizedBox(height: 16),
              if (_selected == null)
                SectionCard(
                  padding: const EdgeInsets.all(18),
                  child: Row(
                    children: <Widget>[
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: const Icon(
                          Icons.touch_app_outlined,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          'Pilih karyawan terlebih dahulu untuk menampilkan form edit.',
                          style: TextStyle(
                            fontSize: 12.5,
                            height: 1.45,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else ...<Widget>[
                _buildSection(
                  nomor: '01',
                  icon: Icons.manage_accounts_outlined,
                  title: 'Data Akun',
                  subtitle: 'Identitas login dan kontak karyawan',
                  children: <Widget>[
                    AppTextField(
                      label: 'Nama Lengkap',
                      hint: 'Masukkan nama lengkap',
                      controller: _namaController,
                      prefixIcon: Icons.badge_outlined,
                      validator: (String? value) =>
                          _wajib(value, 'Nama Lengkap'),
                    ),
                    const SizedBox(height: 14),
                    AppTextField(
                      label: 'Username',
                      hint: 'Masukkan username',
                      controller: _usernameController,
                      prefixIcon: Icons.person_outline_rounded,
                      validator: (String? value) => _wajib(value, 'Username'),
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
                      controller: _mobileController,
                      keyboardType: TextInputType.phone,
                      prefixIcon: Icons.phone_outlined,
                      validator: WhatsAppHelper.validatePhone,
                    ),
                    const SizedBox(height: 14),
                    AppTextField(
                      label: 'Password Baru (Opsional)',
                      hint: 'Kosongkan jika tidak diubah',
                      controller: _passwordController,
                      obscureText: true,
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
                      onChanged: _onDivisiChanged,
                      validator: (String? v) =>
                          _divisiOptions.isEmpty ? null : _wajib(v, 'Divisi'),
                    ),
                    const SizedBox(height: 14),
                    AppFormDropdown<String>(
                      key: ValueKey<String>('departemen_${_divisi ?? ''}'),
                      label: 'Departemen',
                      value: _departemen,
                      hint: _divisi == null
                          ? 'Pilih divisi terlebih dahulu'
                          : 'Pilih departemen',
                      prefixIcon: Icons.business_outlined,
                      enabled: _divisi != null,
                      items: _departemenItems(),
                      onChanged: (String? v) => setState(() {
                        _departemen = v;
                        _departemenOtomatis = false;
                      }),
                      validator: (String? v) {
                        if (_divisi == null || _departemenTersedia().isEmpty) {
                          return null;
                        }
                        return _wajib(v, 'Departemen');
                      },
                    ),
                    if (_departemenOtomatis)
                      const Padding(
                        padding: EdgeInsets.only(top: 6),
                        child: Text(
                          'Otomatis mengikuti departemen dari divisi terpilih',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    const SizedBox(height: 14),
                    AppFormDropdown<String>(
                      label: 'Jabatan',
                      value: _jabatan,
                      hint: 'Pilih jabatan (default: Employee)',
                      prefixIcon: Icons.badge_outlined,
                      items: _jabatanItems(),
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
                    AppTextField(
                      label: 'Tanggal Lahir',
                      hint: 'Pilih tanggal',
                      controller: _tanggalLahirController,
                      prefixIcon: Icons.cake_outlined,
                      readOnly: true,
                      onTap: _pickTanggalLahir,
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                PrimaryButton(
                  label: 'Simpan Perubahan',
                  icon: Icons.save_rounded,
                  isLoading: _isSaving,
                  onPressed: _simpan,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPickerCard() {
    final KaryawanItem? selected = _selected;
    if (selected == null) {
      return SectionCard(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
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
            InkWell(
              onTap: _isLoading ? null : _pilihKaryawan,
              borderRadius: BorderRadius.circular(16),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.field,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: <Widget>[
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.09),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: _isLoading
                          ? const Padding(
                              padding: EdgeInsets.all(12),
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(
                              Icons.search_rounded,
                              color: AppColors.primary,
                            ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Pilih Karyawan',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Cari berdasarkan nama, username, atau NIK',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: AppColors.textSecondary,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    final List<String> chips = <String>[
      if (selected.divisi.isNotEmpty) selected.divisi,
      if (selected.departemen.isNotEmpty) selected.departemen,
      if (selected.displayJabatan.isNotEmpty) selected.displayJabatan,
    ];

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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Stack(
                clipBehavior: Clip.none,
                children: <Widget>[
                  _AvatarCircle(
                    initials: _initials(selected.namaLengkap),
                    size: 50,
                    background: Colors.white.withValues(alpha: 0.18),
                    foreground: Colors.white,
                    image: avatarImageProvider(selected.avatar),
                  ),
                  Positioned(
                    right: -3,
                    bottom: -3,
                    child: Material(
                      color: Colors.white,
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: _isUploadingAvatar ? null : _ubahFotoProfil,
                        child: Padding(
                          padding: const EdgeInsets.all(5),
                          child: _isUploadingAvatar
                              ? const SizedBox(
                                  width: 12,
                                  height: 12,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: AppColors.primary,
                                  ),
                                )
                              : const Icon(
                                  Icons.photo_camera_rounded,
                                  size: 13,
                                  color: AppColors.primary,
                                ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      selected.namaLengkap.isEmpty
                          ? 'Tanpa Nama'
                          : selected.namaLengkap,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      selected.username.isEmpty
                          ? 'Tanpa username'
                          : '@${selected.username}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Colors.white70,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (selected.email.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                const Icon(
                  Icons.mail_outline_rounded,
                  size: 14,
                  color: Colors.white70,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    selected.email,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: Colors.white70,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (chips.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                for (final String chip in chips)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      chip,
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _pilihKaryawan,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: BorderSide(
                      color: Colors.white.withValues(alpha: 0.35),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.swap_horiz_rounded, size: 17),
                  label: const Text('Ganti Karyawan'),
                ),
              ),
              if (selected.mobileNo.isNotEmpty) ...<Widget>[
                const SizedBox(width: 8),
                IconButton(
                  tooltip: 'Chat WhatsApp',
                  onPressed: () => WhatsAppHelper.openChat(
                    context,
                    phone: selected.mobileNo,
                    message:
                        'Halo ${selected.namaLengkap}, terkait data karyawan Anda.',
                  ),
                  style: IconButton.styleFrom(
                    foregroundColor: Colors.white,
                    backgroundColor: Colors.white.withValues(alpha: 0.16),
                  ),
                  icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
                ),
              ],
            ],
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
}

class _AvatarCircle extends StatelessWidget {
  const _AvatarCircle({
    required this.initials,
    this.size = 42,
    this.background,
    this.foreground,
    this.image,
  });

  final String initials;
  final double size;
  final Color? background;
  final Color? foreground;
  final ImageProvider? image;

  @override
  Widget build(BuildContext context) {
    final ImageProvider? foto = image;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: background ?? AppColors.primary.withValues(alpha: 0.1),
        shape: BoxShape.circle,
      ),
      child: foto == null
          ? Text(
              initials,
              style: TextStyle(
                fontSize: size * 0.32,
                fontWeight: FontWeight.w800,
                color: foreground ?? AppColors.primary,
              ),
            )
          : Image(
              image: foto,
              width: size,
              height: size,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Text(
                initials,
                style: TextStyle(
                  fontSize: size * 0.32,
                  fontWeight: FontWeight.w800,
                  color: foreground ?? AppColors.primary,
                ),
              ),
            ),
    );
  }
}

class _KaryawanPickerSheet extends StatefulWidget {
  const _KaryawanPickerSheet({required this.items});

  final List<KaryawanItem> items;

  @override
  State<_KaryawanPickerSheet> createState() => _KaryawanPickerSheetState();
}

class _KaryawanPickerSheetState extends State<_KaryawanPickerSheet> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<KaryawanItem> get _filtered {
    final String keyword = _query.trim().toLowerCase();
    if (keyword.isEmpty) return widget.items;
    return widget.items
        .where(
          (KaryawanItem item) =>
              item.username.toLowerCase().contains(keyword) ||
              item.namaLengkap.toLowerCase().contains(keyword) ||
              item.nik.toLowerCase().contains(keyword),
        )
        .toList();
  }

  String _initials(String name) {
    final List<String> parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((String p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) + parts.last.substring(0, 1))
        .toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final List<KaryawanItem> tampil = _filtered;
    return ConstrainedBox(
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
            const SizedBox(height: 16),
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
              'Pilih satu karyawan untuk mulai mengedit datanya.',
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
                hintText: 'Cari nama, username, atau NIK...',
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
            const SizedBox(height: 10),
            Flexible(
              child: tampil.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            Icons.person_search_rounded,
                            size: 34,
                            color: AppColors.textSecondary.withValues(alpha: 0.6),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Tidak ada karyawan yang cocok',
                            style: TextStyle(
                              fontSize: 13,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    )
                  : ListView.separated(
                      itemCount: tampil.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (BuildContext context, int index) {
                        final KaryawanItem item = tampil[index];
                        return Material(
                          color: Colors.transparent,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () => Navigator.of(context).pop(item),
                            child: Ink(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Row(
                                children: <Widget>[
                                  _AvatarCircle(
                                    initials: _initials(item.namaLengkap),
                                    image: avatarImageProvider(item.avatar),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          item.namaLengkap.isEmpty
                                              ? 'Tanpa Nama'
                                              : item.namaLengkap,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.textPrimary,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          item.username.isEmpty
                                              ? 'Tanpa username'
                                              : '@${item.username}',
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                        if (item.email.isNotEmpty) ...<Widget>[
                                          const SizedBox(height: 2),
                                          Text(
                                            item.email,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: AppColors.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  const Icon(
                                    Icons.chevron_right_rounded,
                                    color: AppColors.textSecondary,
                                  ),
                                ],
                              ),
                            ),
                          ),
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
