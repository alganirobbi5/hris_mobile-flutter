import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/api_config.dart';
import '../config/avatar_catalog.dart';
import '../config/company_config.dart';
import '../services/app_session.dart';
import '../services/avatar_service.dart';
import '../services/birthday_service.dart';
import '../services/company_profile.dart';
import '../services/employee_request.dart';
import '../services/leave_balance.dart';
import '../services/profile_avatar_store.dart';
import '../services/profile_credential_service.dart';
import '../services/profile_email_store.dart';
import '../theme/app_theme.dart';
import '../utils/whatsapp_helper.dart';
import '../widgets/app_text_field.dart';
import '../widgets/avatar_picker_sheet.dart';
import '../widgets/glass_app_bar.dart';
import '../widgets/info_row.dart';
import '../widgets/lanyard_card.dart';
import '../widgets/primary_button.dart';
import '../widgets/section_card.dart';
import 'login_screen.dart';
import '../widgets/app_refresh_indicator.dart';

class ProfilScreen extends StatefulWidget {
  const ProfilScreen({super.key, this.httpClient});

  final http.Client? httpClient;

  @override
  State<ProfilScreen> createState() => _ProfilScreenState();
}

class _ProfilScreenState extends State<ProfilScreen> {
  static const String _uploadsBaseUrl = 'https://hris.deswaintegragroup.id/hris/uploads';

  final ImagePicker _imagePicker = ImagePicker();

  bool _isLoading = true;
  bool _isUploadingAvatar = false;
  bool _isSavingEmail = false;
  bool _isSavingPhone = false;
  bool _isSavingCredential = false;
  bool _isLanyard = false;
  String? _error;
  Map<String, dynamic>? _profil;
  int? _userId;
  String? _selectedAvatarId;
  String? _avatarUrl;
  ImageProvider? _avatarProvider;
  String _companyName = CompanyConfig.namaPerusahaan;
  String _companyCode = CompanyConfig.kodePerusahaan;

  @override
  void initState() {
    super.initState();
    LeaveBalanceService.quotaRevision.addListener(_onQuotaRevision);
    _loadCompany();
    _fetchProfil();
  }

  void _onQuotaRevision() {
    if (mounted) setState(() {});
  }

  Future<void> _loadCompany({bool refreshFromApi = true}) async {
    final CompanyProfileData local = await CompanyProfile.load();
    if (!mounted) return;
    setState(() {
      _companyName = local.name;
      _companyCode = local.code;
    });
    if (!refreshFromApi) return;
    final CompanyProfileData? server = await CompanyProfile.fetch();
    if (server == null || !mounted) return;
    setState(() {
      _companyName = server.name;
      _companyCode = server.code;
    });
  }

  Future<void> _fetchProfil() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      // 1. Ambil data user dari penyimpanan HP
      final prefs = await SharedPreferences.getInstance();
      await AppSession.restore(prefs);
      _userId = await AppSession.resolveUserId(prefs);
      await ProfileAvatarStore.migrateLegacy(_userId);
      String? savedAvatar;
      String? savedAvatarImage;
      try {
        savedAvatar = await ProfileAvatarStore.load(_userId);
        savedAvatarImage = await ProfileAvatarStore.loadImage(_userId);
      } catch (_) {
        // Avatar lokal opsional; kegagalan tidak boleh menghalangi profil/logout.
      }
      final String? savedAvatarFile = savedAvatarImage;

      if (!mounted) return;

      setState(() {
        _selectedAvatarId = savedAvatar;
        _setAvatarUrl(
          (savedAvatarFile == null || savedAvatarFile.trim().isEmpty)
              ? null
              : _resolveAvatarUrl(savedAvatarFile),
        );
      });

      if (_userId == null) {
        setState(() {
          _error = 'Sesi login tidak ditemukan. Silakan login ulang.';
          _isLoading = false;
        });
        return;
      }

      // 2. Siapkan request ke profil.php dengan otentikasi Bearer Token
      final String? token = await AppSession.resolveToken();

      final int? employeeId = await AppSession.currentEmployeeId();
      // Admin HR tanpa employee tetap bisa mengambil profil (termasuk email)
      // dari endpoint profil.php tanpa query employee_id.
      final Uri url = employeeId == null
          ? EmployeeRequest.profileSelf()
          : EmployeeRequest.profile(employeeId);

      final http.Response response = await http
          .get(url, headers: ApiConfig.authHeaders(token))
          .timeout(const Duration(seconds: 20));

      if (!mounted) return;

      if (response.statusCode == 200) {
        final Map<String, dynamic> profil = _parseProfil(response.body);
        final String? cachedEmail = await ProfileEmailStore.load(_userId);
        final String serverEmail = profil['email']?.toString().trim() ?? '';
        if (serverEmail.isEmpty && cachedEmail != null) {
          profil['email'] = cachedEmail;
        }
        final dynamic serverAvatar = profil['avatar'];
        final String serverAvatarText = serverAvatar is String
            ? serverAvatar.trim()
            : '';
        final bool isDataUrl = serverAvatarText.startsWith('data:');

        // Server adalah sumber utama foto profil: HR dapat mengubah foto
        // karyawan dari halaman Edit Karyawan, jadi cache lokal harus ikut
        // diperbarui agar tidak menampilkan foto lama.
        String? effectiveAvatar = savedAvatarFile;
        if (serverAvatarText.isNotEmpty) {
          final String stored = isDataUrl
              ? serverAvatarText
              : _resolveAvatarUrl(serverAvatarText);
          await ProfileAvatarStore.saveImage(_userId, stored);
          await ProfileAvatarStore.save(_userId, null);
          ProfileAvatarStore.notify();
          effectiveAvatar = stored;
        }

        if (!mounted) return;
        setState(() {
          _profil = profil;
          _setAvatarUrl(
            (effectiveAvatar == null || effectiveAvatar.trim().isEmpty)
                ? null
                : _resolveAvatarUrl(effectiveAvatar),
          );
          if (serverAvatarText.isNotEmpty) _selectedAvatarId = null;
          _isLoading = false;
        });
      } else {
        // Jangan menghalangi halaman profil/logout bila data server gagal dimuat.
        await _applySessionProfile();
      }
    } on FormatException {
      await _applySessionProfile();
    } catch (_) {
      await _applySessionProfile();
    }
  }

  Future<void> _applySessionProfile() async {
    final String? cachedEmail = await ProfileEmailStore.load(_userId);
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String rawName =
        (AppSession.name ??
                AppSession.username ??
                prefs.getString('nama_lengkap') ??
                '')
            .toString()
            .trim();
    final String rawUsername =
        (AppSession.username ?? prefs.getString('username') ?? '')
            .toString()
            .trim();
    final String rawRole = (AppSession.role ?? prefs.getString('role') ?? '')
        .toString()
        .trim();
    if (!mounted) return;
    setState(() {
      _profil = <String, dynamic>{
        'nama_lengkap': rawName.isEmpty ? 'Pengguna' : rawName,
        'role': rawRole,
        'username': rawUsername.isEmpty ? 'Belum tersedia' : rawUsername,
        'email': cachedEmail ?? 'Belum tersedia',
      };
      _isLoading = false;
      _error = null;
    });
  }

  Map<String, dynamic> _parseProfil(String body) {
    final dynamic decoded = jsonDecode(body);
    dynamic data = decoded;

    if (decoded is Map<String, dynamic>) {
      final dynamic nestedData = decoded['data'];
      if (nestedData is Map<String, dynamic>) {
        data = nestedData;
      } else if (nestedData is List &&
          nestedData.isNotEmpty &&
          nestedData.first is Map<String, dynamic>) {
        data = nestedData.first;
      }
    } else if (decoded is List &&
        decoded.isNotEmpty &&
        decoded.first is Map<String, dynamic>) {
      data = decoded.first;
    }

    if (data is! Map<String, dynamic>) {
      throw const FormatException('Data profil tidak ditemukan.');
    }

    return data;
  }

  String _profileValue(String key) {
    final dynamic value = _profil?[key];
    if (value == null) return 'Belum tersedia';

    final String text = value.toString().trim();
    return text.isEmpty ? 'Belum tersedia' : text;
  }

  String get _name => _profileValue('nama_lengkap');
  String get _role => _profileValue('role');
  String get _email => _profileValue('email');
  String get _username => _profileValue('username');

  String _profileValueAny(List<String> keys) {
    final Map<String, dynamic>? data = _profil;
    if (data == null) return 'Belum tersedia';
    for (final String key in keys) {
      final dynamic value = data[key];
      if (value != null) {
        final String text = value.toString().trim();
        if (text.isNotEmpty && text.toLowerCase() != 'null') return text;
      }
    }
    return 'Belum tersedia';
  }

  String get _divisi => _profileValueAny(const <String>['divisi', 'division']);
  String get _departemen => _profileValueAny(const <String>['departemen', 'department', 'dept']);
  String get _posisi => _profileValueAny(const <String>['posisi', 'position', 'nama_posisi']);
  String get _jabatanProfil => _profileValueAny(const <String>['jabatan', 'designation', 'designation_name']);

  bool get _isLeaderProfile {
    final Map<String, dynamic>? data = _profil;
    if (data == null) return AppSession.isLeaveLeader;
    final dynamic leaderVal =
        data['is_leader'] ?? data['is_leave_leader'] ?? data['leader'] ?? data['isLeader'];
    if (leaderVal is bool) return leaderVal;
    if (leaderVal is num) return leaderVal == 1;
    final String text = leaderVal?.toString().trim().toLowerCase() ?? '';
    if (text == '1' || text == 'true' || text == 'yes') return true;
    return AppSession.isLeaveLeader;
  }

  String get _displayJabatan {
    final String posisiText = _posisi == 'Belum tersedia' ? '' : _posisi.trim();
    final String jabatanText = _jabatanProfil == 'Belum tersedia' ? '' : _jabatanProfil.trim();
    final String roleText = _role == 'Belum tersedia' ? '' : _role.trim().toLowerCase();
    final String kustom = <String>[posisiText, jabatanText].firstWhere(
      (String value) => value.isNotEmpty && value.toLowerCase() != 'employee',
      orElse: () => '',
    );
    if (kustom.isNotEmpty) return kustom;
    if (roleText == 'hr' ||
        roleText == 'super_admin' ||
        roleText == 'superadmin') {
      return 'HRD';
    }
    if (_isLeaderProfile || roleText == 'leader') return 'Leader';
    return 'Employee';
  }

  String get _tanggalLahir {
    final Map<String, dynamic>? data = _profil;
    if (data == null) return 'Belum tersedia';
    final DateTime? tanggal =
        BirthdayService.parseTanggalLahir(BirthdayService.tanggalLahirDari(data));
    if (tanggal == null) return 'Belum tersedia';
    return DateFormat('d MMMM yyyy', 'id_ID').format(tanggal);
  }

  String get _phone {
    final Map<String, dynamic>? data = _profil;
    if (data == null) return 'Belum tersedia';
    for (final String key in <String>[
      'mobile_no',
      'no_hp',
      'phone',
      'whatsapp',
    ]) {
      final String value = data[key]?.toString().trim() ?? '';
      if (value.isNotEmpty && value.toLowerCase() != 'null') return value;
    }
    return 'Belum tersedia';
  }

  String get _leaveQuota {
    final MyLeaveQuota? cached = LeaveBalanceService.lastQuota;
    if (cached != null) return MyLeaveQuota.formatHari(cached.remainingDays);

    final Map<String, dynamic>? data = _profil;
    if (data == null) return 'Belum tersedia';

    final dynamic value =
        data['sisa_kuota_cuti'] ??
        data['sisa_cuti'] ??
        data['kuota_cuti'] ??
        data['leave_quota'] ??
        data['sisa_kuota'];

    if (value == null) return 'Belum tersedia';

    final double? angka = value is num
        ? value.toDouble()
        : double.tryParse(value.toString().trim());
    if (angka != null) return MyLeaveQuota.formatHari(angka);

    final String text = value.toString().trim();
    return text.isEmpty ? 'Belum tersedia' : text;
  }

  String get _initials {
    final String name = _name;
    if (name == 'Belum tersedia') return '?';

    final List<String> parts = name
        .split(RegExp(r'\s+'))
        .where((String part) => part.isNotEmpty)
        .toList();

    if (parts.isEmpty) return '?';

    final String first = parts.first.substring(0, 1).toUpperCase();
    if (parts.length == 1) return first;

    final String last = parts.last.substring(0, 1).toUpperCase();
    return '$first$last';
  }

  Future<void> _pickAndUploadAvatar() async {
    if (_isUploadingAvatar) return;

    final String? pilihan = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (BuildContext sheetContext) {
        return SafeArea(
          child: Container(
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 20),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Material(
              color: Colors.transparent,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const ListTile(
                    title: Text(
                      'Ubah Foto Profil',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  ListTile(
                    leading: const Icon(
                      Icons.face_retouching_natural_outlined,
                      color: AppColors.primary,
                    ),
                    title: const Text('Pilih Avatar'),
                    subtitle: const Text('Koleksi avatar bawaan aplikasi'),
                    onTap: () => Navigator.pop(sheetContext, 'catalog'),
                  ),
                  ListTile(
                    leading: const Icon(
                      Icons.photo_camera_outlined,
                      color: AppColors.primary,
                    ),
                    title: const Text('Kamera'),
                    onTap: () => Navigator.pop(sheetContext, 'camera'),
                  ),
                  ListTile(
                    leading: const Icon(
                      Icons.photo_library_outlined,
                      color: AppColors.primary,
                    ),
                    title: const Text('Galeri'),
                    onTap: () => Navigator.pop(sheetContext, 'gallery'),
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
        );
      },
    );
    if (pilihan == null) return;
    if (pilihan == 'catalog') {
      // Tunggu route sheet pertama selesai ditutup agar sheet katalog tidak
      // ikut ter-pop oleh animasi navigasi sebelumnya.
      await Future<void>.delayed(const Duration(milliseconds: 300));
      if (mounted) await _openAvatarPicker();
      return;
    }
    final ImageSource source = pilihan == 'camera'
        ? ImageSource.camera
        : ImageSource.gallery;

    XFile? photo;
    try {
      photo = await _imagePicker.pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 1600,
      );
    } catch (_) {
      if (!mounted) return;
      _showMessage('Tidak dapat membuka kamera/galeri.');
      return;
    }
    if (photo == null) return;

    await _uploadAvatar(photo);
  }

  Future<String?> _unggahAvatarKeServer({
    required List<int> bytes,
    required String filename,
    String? mimeType,
  }) async {
    try {
      final int? employeeId = await AppSession.currentEmployeeId();
      final String username = (AppSession.username ?? '').trim();
      if ((employeeId == null || employeeId <= 0) && username.isEmpty) {
        return null;
      }
      return await AvatarService.upload(
        employeeId: employeeId,
        username: username,
        bytes: bytes,
        filename: filename,
        mimeType: mimeType,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _uploadAvatar(XFile photo) async {
    _userId ??= await AppSession.resolveUserId();
    setState(() => _isUploadingAvatar = true);

    try {
      final List<int> bytes = await photo.readAsBytes();
      final String? photoMime = photo.mimeType;
      final String mime = (photoMime == null || photoMime.isEmpty)
          ? 'image/jpeg'
          : photoMime;
      final String dataUrl = 'data:$mime;base64,${base64Encode(bytes)}';

      final String? serverAvatar = await _unggahAvatarKeServer(
        bytes: bytes,
        filename: photo.name,
        mimeType: mime,
      );
      final String stored =
          serverAvatar == null ? dataUrl : _resolveAvatarUrl(serverAvatar);

      await ProfileAvatarStore.saveImage(_userId, stored);
      await ProfileAvatarStore.save(_userId, null);
      ProfileAvatarStore.notify();

      if (!mounted) return;
      setState(() {
        _setAvatarUrl(stored);
        _selectedAvatarId = null;
      });
      _showMessage(
        serverAvatar == null
            ? 'Avatar tersimpan di perangkat (gagal sinkron ke server).'
            : 'Avatar berhasil disimpan.',
      );
    } catch (_) {
      if (!mounted) return;
      _showMessage('Gagal menyimpan avatar.');
    } finally {
      if (mounted) setState(() => _isUploadingAvatar = false);
    }
  }

  Future<void> _uploadCatalogAvatar(String avatarId, String assetPath) async {
    _userId ??= await AppSession.resolveUserId();
    setState(() => _isUploadingAvatar = true);

    try {
      final ByteData data = await rootBundle.load(assetPath);
      final List<int> bytes = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );
      final String dataUrl = 'data:image/png;base64,${base64Encode(bytes)}';

      final String? serverAvatar = await _unggahAvatarKeServer(
        bytes: bytes,
        filename: assetPath.split('/').last,
        mimeType: 'image/png',
      );
      final String stored =
          serverAvatar == null ? dataUrl : _resolveAvatarUrl(serverAvatar);

      await ProfileAvatarStore.saveImage(_userId, stored);
      await ProfileAvatarStore.save(
        _userId,
        serverAvatar == null ? avatarId : null,
      );
      ProfileAvatarStore.notify();

      if (!mounted) return;
      setState(() {
        _setAvatarUrl(stored);
        _selectedAvatarId = serverAvatar == null ? avatarId : null;
      });
      _showMessage(
        serverAvatar == null
            ? 'Avatar tersimpan di perangkat (gagal sinkron ke server).'
            : 'Avatar berhasil disimpan.',
      );
    } catch (_) {
      if (!mounted) return;
      _showMessage('Gagal menyimpan avatar.');
    } finally {
      if (mounted) setState(() => _isUploadingAvatar = false);
    }
  }

  String _avatarFileName(String value) {
    final String trimmed = value.trim();
    final Uri? uri = Uri.tryParse(trimmed);
    if (uri != null && uri.pathSegments.isNotEmpty) {
      return uri.pathSegments.last;
    }
    return trimmed.split('/').last;
  }

  String _resolveAvatarUrl(String value) {
    final String trimmed = value.trim();
    if (trimmed.startsWith('data:')) {
      return trimmed;
    }
    final String? managed = ApiConfig.managedRelativePath(trimmed);
    if (managed != null) {
      return ApiConfig.lampiranProxyUrl(managed);
    }
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return ApiConfig.secureWebUrl(trimmed);
    }
    final String fileName = _avatarFileName(trimmed);
    return ApiConfig.secureWebUrl('$_uploadsBaseUrl/$fileName');
  }

  void _setAvatarUrl(String? value) {
    final String trimmed = (value ?? '').trim();
    _avatarUrl = trimmed.isEmpty ? null : trimmed;
    ImageProvider? provider;
    if (_avatarUrl != null) {
      if (_avatarUrl!.startsWith('data:image/')) {
        final int comma = _avatarUrl!.indexOf(',');
        if (comma > 0) {
          try {
            provider = MemoryImage(
              base64Decode(_avatarUrl!.substring(comma + 1)),
            );
          } catch (_) {
            provider = null;
          }
        }
      } else if (_avatarUrl!.startsWith('http://') ||
          _avatarUrl!.startsWith('https://')) {
        provider = NetworkImage(ApiConfig.secureWebUrl(_avatarUrl!));
      }
    }
    _avatarProvider = provider;
  }

  Future<void> _openAvatarPicker() async {
    final String? result = await showAvatarPicker(
      context,
      selectedId: _selectedAvatarId,
    );
    if (result == null) return;

    final String? avatarId = result.isEmpty ? null : result;

    if (avatarId == null) {
      _userId ??= await AppSession.resolveUserId();
      await ProfileAvatarStore.saveImage(_userId, null);
      await ProfileAvatarStore.save(_userId, null);
      ProfileAvatarStore.notify();
      if (!mounted) return;
      setState(() {
        _selectedAvatarId = null;
        _setAvatarUrl(null);
      });
      return;
    }

    final ProfileAvatarEntry? entry = ProfileAvatarCatalog.byId(avatarId);
    if (entry == null) return;
    await _uploadCatalogAvatar(entry.id, entry.assetPath);
  }

  Widget _avatarImage(Widget fallback) {
    final ImageProvider? provider = _avatarProvider;
    if (provider == null) return fallback;
    return Image(
      image: provider,
      width: 90,
      height: 90,
      fit: BoxFit.cover,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => fallback,
    );
  }

  Widget _buildAvatar({bool readOnly = false}) {
    final ProfileAvatarEntry? avatar = ProfileAvatarCatalog.byId(
      _selectedAvatarId,
    );
    final bool hasImage = _avatarUrl != null || avatar != null;
    final Widget initials = Text(
      _initials,
      style: const TextStyle(
        fontSize: 30,
        fontWeight: FontWeight.w800,
        letterSpacing: 1,
        color: Colors.white,
      ),
    );

    return Semantics(
      button: !readOnly,
      label: readOnly ? 'Foto profil' : 'Ubah foto profil',
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          GestureDetector(
            onTap: readOnly ? null : _pickAndUploadAvatar,
            child: Container(
              width: 96,
              height: 96,
              padding: EdgeInsets.all(hasImage ? 3 : 0),
              decoration: BoxDecoration(
                gradient: hasImage ? null : AppColors.primaryGradient,
                color: hasImage ? AppColors.surface : null,
                shape: BoxShape.circle,
                border: hasImage ? Border.all(color: AppColors.border) : null,
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.28),
                    blurRadius: 22,
                    offset: const Offset(0, 9),
                  ),
                ],
              ),
              alignment: Alignment.center,
              child: _isUploadingAvatar
                  ? CircularProgressIndicator(
                      color: hasImage ? AppColors.primary : Colors.white,
                    )
                  : _avatarUrl != null
                  ? ClipOval(child: _avatarImage(initials))
                  : avatar != null
                  ? ClipOval(
                      child: Image.asset(
                        avatar.assetPath,
                        width: 90,
                        height: 90,
                        fit: BoxFit.cover,
                      ),
                    )
                  : initials,
            ),
          ),
          if (!readOnly)
            Positioned(
              right: -2,
              bottom: -2,
              child: Material(
                color: AppColors.primary,
                shape: const CircleBorder(),
                elevation: 3,
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: _isUploadingAvatar ? null : _pickAndUploadAvatar,
                  child: SizedBox(
                    width: 30,
                    height: 30,
                    child: _isUploadingAvatar
                        ? const Center(
                            child: SizedBox(
                              width: 15,
                              height: 15,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            ),
                          )
                        : const Icon(
                            Icons.edit_rounded,
                            size: 15,
                            color: Colors.white,
                          ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildEmailRow() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(11),
            ),
            child: const Icon(
              Icons.mail_outline_rounded,
              size: 19,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text(
                  'Email',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  _email,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    height: 1.3,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Material(
            color: AppColors.primary.withValues(alpha: 0.08),
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: _isSavingEmail ? null : _showEditEmailDialog,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: _isSavingEmail
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(
                        Icons.edit_outlined,
                        size: 18,
                        color: AppColors.primary,
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showEditEmailDialog() async {
    final TextEditingController emailController = TextEditingController(
      text: _email == 'Belum tersedia' ? '' : _email,
    );
    final GlobalKey<FormState> formKey = GlobalKey<FormState>();

    final String? emailBaru = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('Ubah Email'),
          content: IntrinsicHeight(
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    AppTextField(
                      label: 'Email',
                      hint: 'nama@perusahaan.com',
                      controller: emailController,
                      keyboardType: TextInputType.emailAddress,
                      prefixIcon: Icons.mail_outline_rounded,
                      validator: (String? value) {
                        final String text = (value ?? '').trim();
                        if (text.isEmpty) return 'Email wajib diisi';
                        final RegExp pattern = RegExp(
                          r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$',
                        );
                        if (!pattern.hasMatch(text)) {
                          return 'Format email tidak valid';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () {
                if (!formKey.currentState!.validate()) return;
                Navigator.of(dialogContext).pop(emailController.text.trim());
              },
              child: const Text('Simpan'),
            ),
          ],
        );
      },
    );

    if (emailBaru == null || emailBaru.isEmpty || !mounted) return;
    await _saveEmail(emailBaru);
    if (mounted) await _fetchProfil();
  }

  Future<bool> _saveEmail(String email) async {
    if (mounted) setState(() => _isSavingEmail = true);
    bool saved = false;
    String message = 'Gagal menyimpan email.';
    final bool ownsClient = widget.httpClient == null;
    final http.Client client = widget.httpClient ?? http.Client();
    try {
      final String? token = await AppSession.resolveToken();
      final String bodyJson = jsonEncode(
        EmployeeRequest.profileUpdateBody(email),
      );
      http.Response response = await client
          .post(
            EmployeeRequest.profileUpdate(),
            headers: ApiConfig.authHeaders(token),
            body: bodyJson,
          )
          .timeout(const Duration(seconds: 20));
      if (response.statusCode == 404 || response.statusCode == 405) {
        response = await http
            .post(
              EmployeeRequest.profileUpdateFallback(),
              headers: ApiConfig.authHeaders(token),
              body: bodyJson,
            )
            .timeout(const Duration(seconds: 20));
      }
      dynamic decoded;
      try {
        decoded = jsonDecode(response.body);
      } on FormatException {
        decoded = null;
      }
      final Map<String, dynamic>? body = decoded is Map<String, dynamic>
          ? decoded
          : null;
      final String? serverMessage = body?['message']?.toString();
      final bool httpSukses =
          response.statusCode >= 200 && response.statusCode < 300;
      final String? statusTeks = body?['status']?.toString();
      final bool serverTolak =
          body?['success'] == false ||
          (statusTeks != null &&
              statusTeks.toLowerCase() != 'success' &&
              statusTeks.toLowerCase() != 'ok');
      saved = httpSukses && !serverTolak;
      if (saved) {
        await ProfileEmailStore.save(_userId, email.trim());
        if (_profil != null) {
          _profil!['email'] = email.trim();
        }
        message = 'Email berhasil diperbarui';
      } else {
        message = (serverMessage != null && serverMessage.trim().isNotEmpty)
            ? serverMessage.trim()
            : 'Gagal menyimpan email (HTTP ${response.statusCode}).';
      }
    } catch (e) {
      saved = false;
      message = 'Gagal terhubung ke server: $e';
    } finally {
      if (ownsClient) client.close();
    }
    if (!mounted) return saved;
    setState(() => _isSavingEmail = false);
    _showMessage(message);
    return saved;
  }

  Future<void> _showEditNameDialog() async {
    final TextEditingController nameController = TextEditingController(
      text: _name == 'Belum tersedia' ? '' : _name,
    );
    final GlobalKey<FormState> formKey = GlobalKey<FormState>();
    final String? namaBaru = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('Ubah Nama'),
          content: IntrinsicHeight(
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    AppTextField(
                      label: 'Nama Lengkap',
                      hint: 'Masukkan nama lengkap',
                      controller: nameController,
                      prefixIcon: Icons.person_outline_rounded,
                      validator: (String? value) =>
                          (value == null || value.trim().isEmpty)
                          ? 'Nama wajib diisi'
                          : null,
                    ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () {
                if (!formKey.currentState!.validate()) return;
                Navigator.of(dialogContext).pop(nameController.text.trim());
              },
              child: const Text('Simpan'),
            ),
          ],
        );
      },
    );
    if (namaBaru == null || namaBaru.isEmpty || !mounted) return;
    await _saveName(namaBaru);
    if (mounted) await _fetchProfil();
  }

  Future<void> _saveName(String nama) async {
    final bool ownsClient = widget.httpClient == null;
    final http.Client client = widget.httpClient ?? http.Client();
    String message = 'Gagal menyimpan nama.';
    try {
      final String? token = await AppSession.resolveToken();
      final http.Response response = await client
          .post(
            EmployeeRequest.profileUpdateFallback(),
            headers: ApiConfig.authHeaders(token),
            body: jsonEncode(<String, dynamic>{'nama_lengkap': nama.trim()}),
          )
          .timeout(const Duration(seconds: 20));
      dynamic decoded;
      try {
        decoded = jsonDecode(response.body);
      } on FormatException {
        decoded = null;
      }
      final Map<String, dynamic>? body = decoded is Map<String, dynamic>
          ? decoded
          : null;
      final String? serverMessage = body?['message']?.toString();
      final String? statusTeks = body?['status']?.toString().toLowerCase();
      final bool serverTolak =
          body?['success'] == false ||
          (statusTeks != null && statusTeks != 'success' && statusTeks != 'ok');
      final bool sukses =
          response.statusCode >= 200 &&
          response.statusCode < 300 &&
          !serverTolak;
      if (sukses) {
        final SharedPreferences prefs = await SharedPreferences.getInstance();
        await prefs.setString('nama_lengkap', nama.trim());
        AppSession.name = nama.trim();
        if (_profil != null) _profil!['nama_lengkap'] = nama.trim();
        message = 'Nama berhasil diperbarui';
      } else {
        message = (serverMessage != null && serverMessage.trim().isNotEmpty)
            ? serverMessage.trim()
            : 'Gagal menyimpan nama (HTTP ${response.statusCode}).';
      }
    } catch (_) {
      message = 'Gagal terhubung ke server.';
    } finally {
      if (ownsClient) client.close();
    }
    if (!mounted) return;
    _showMessage(message);
  }

  bool get _bolehUbahUsername => AppSession.isSuperAdmin || AppSession.isHr;

  Widget _buildCredentialRow({
    required IconData icon,
    required String label,
    required String value,
    required VoidCallback? onEdit,
    required bool isSaving,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, size: 19, color: AppColors.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    height: 1.3,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (onEdit != null)
            Material(
              color: AppColors.primary.withValues(alpha: 0.08),
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: isSaving ? null : onEdit,
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: isSaving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(
                          Icons.edit_outlined,
                          size: 18,
                          color: AppColors.primary,
                        ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildUsernameRow() {
    return _buildCredentialRow(
      icon: Icons.person_outline_rounded,
      label: 'Username',
      value: _username,
      onEdit: _bolehUbahUsername ? _showEditUsernameDialog : null,
      isSaving: _isSavingCredential,
    );
  }

  Widget _buildPasswordRow() {
    return _buildCredentialRow(
      icon: Icons.lock_outline_rounded,
      label: 'Password',
      value: '••••••••',
      onEdit: _showEditPasswordDialog,
      isSaving: _isSavingCredential,
    );
  }

  Widget _buildPhoneRow() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(11),
            ),
            child: const Icon(
              Icons.phone_outlined,
              size: 19,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text(
                  'No. HP (WhatsApp)',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  _phone,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    height: 1.3,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Material(
            color: AppColors.primary.withValues(alpha: 0.08),
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: _isSavingPhone ? null : _showEditPhoneDialog,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: _isSavingPhone
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(
                        Icons.edit_outlined,
                        size: 18,
                        color: AppColors.primary,
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showEditPhoneDialog() async {
    final TextEditingController phoneController = TextEditingController(
      text: _phone == 'Belum tersedia' ? '' : _phone,
    );
    final GlobalKey<FormState> formKey = GlobalKey<FormState>();

    final String? phoneBaru = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('Ubah No. HP (WhatsApp)'),
          content: IntrinsicHeight(
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    AppTextField(
                      label: 'No. HP (WhatsApp)',
                      hint: 'Contoh: 08123456789 atau 628123456789',
                      controller: phoneController,
                      keyboardType: TextInputType.phone,
                      maxLength: 15,
                      prefixIcon: Icons.phone_outlined,
                      validator: WhatsAppHelper.validatePhone,
                    ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () {
                if (!formKey.currentState!.validate()) return;
                Navigator.of(dialogContext).pop(phoneController.text.trim());
              },
              child: const Text('Simpan'),
            ),
          ],
        );
      },
    );

    if (phoneBaru == null || !mounted) return;
    await _savePhone(phoneBaru);
    if (mounted) await _fetchProfil();
  }

  Future<void> _savePhone(String phone) async {
    if (!mounted) return;
    setState(() => _isSavingPhone = true);
    bool saved = false;
    String message = 'Gagal menyimpan nomor HP.';
    final bool ownsClient = widget.httpClient == null;
    final http.Client client = widget.httpClient ?? http.Client();
    try {
      final String? token = await AppSession.resolveToken();
      final String bodyJson = jsonEncode(
        EmployeeRequest.profilePhoneUpdateBody(phone),
      );
      http.Response response = await client
          .post(
            EmployeeRequest.profilePhoneUpdate(),
            headers: ApiConfig.authHeaders(token),
            body: bodyJson,
          )
          .timeout(const Duration(seconds: 20));
      if (response.statusCode == 404 || response.statusCode == 405) {
        response = await client
            .post(
              EmployeeRequest.profileUpdateFallback(),
              headers: ApiConfig.authHeaders(token),
              body: bodyJson,
            )
            .timeout(const Duration(seconds: 20));
      }
      dynamic decoded;
      try {
        decoded = jsonDecode(response.body);
      } on FormatException {
        decoded = null;
      }
      final Map<String, dynamic>? body = decoded is Map<String, dynamic>
          ? decoded
          : null;
      final String? serverMessage = body?['message']?.toString();
      final bool httpSukses =
          response.statusCode >= 200 && response.statusCode < 300;
      final String? statusTeks = body?['status']?.toString();
      final bool serverTolak =
          body?['success'] == false ||
          (statusTeks != null &&
              statusTeks.toLowerCase() != 'success' &&
              statusTeks.toLowerCase() != 'ok');
      saved = httpSukses && !serverTolak;
      if (saved) {
        if (_profil != null) {
          _profil!['mobile_no'] = phone.trim();
          _profil!['no_hp'] = phone.trim();
        }
        message = 'No. HP (WhatsApp) berhasil diperbarui';
      } else {
        message = (serverMessage != null && serverMessage.trim().isNotEmpty)
            ? serverMessage.trim()
            : 'Gagal menyimpan nomor HP (HTTP ${response.statusCode}).';
      }
    } catch (_) {
      saved = false;
      message = 'Gagal terhubung ke server.';
    } finally {
      if (ownsClient) client.close();
    }
    if (!mounted) return;
    setState(() => _isSavingPhone = false);
    _showMessage(message);
  }

  Future<void> _showEditUsernameDialog() async {
    final TextEditingController usernameController = TextEditingController(
      text: _username == 'Belum tersedia' ? '' : _username,
    );
    final GlobalKey<FormState> formKey = GlobalKey<FormState>();
    final String? usernameBaru = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('Ubah Username'),
          content: IntrinsicHeight(
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    AppTextField(
                      label: 'Username',
                      hint: 'Masukkan username',
                      controller: usernameController,
                      maxLength: 30,
                      prefixIcon: Icons.person_outline_rounded,
                      validator: (String? value) =>
                          (value == null || value.trim().isEmpty)
                          ? 'Username wajib diisi'
                          : null,
                    ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () {
                if (!formKey.currentState!.validate()) return;
                Navigator.of(dialogContext).pop(usernameController.text.trim());
              },
              child: const Text('Simpan'),
            ),
          ],
        );
      },
    );
    if (usernameBaru == null || usernameBaru.isEmpty || !mounted) return;
    await _saveUsername(usernameBaru);
  }

  Future<void> _saveUsername(String username) async {
    if (!mounted) return;
    setState(() => _isSavingCredential = true);
    String message = 'Gagal menyimpan username.';
    final bool ownsClient = widget.httpClient == null;
    final http.Client client = widget.httpClient ?? http.Client();
    try {
      final String? token = await AppSession.resolveToken();
      final String bodyJson = jsonEncode(
        EmployeeRequest.usernameUpdateBody(username),
      );
      http.Response response = await client
          .post(
            EmployeeRequest.usernameUpdate(),
            headers: ApiConfig.authHeaders(token),
            body: bodyJson,
          )
          .timeout(const Duration(seconds: 20));
      if (response.statusCode == 404 || response.statusCode == 405) {
        response = await client
            .post(
              EmployeeRequest.profileUpdateFallback(),
              headers: ApiConfig.authHeaders(token),
              body: bodyJson,
            )
            .timeout(const Duration(seconds: 20));
      }
      dynamic decoded;
      try {
        decoded = jsonDecode(response.body);
      } on FormatException {
        decoded = null;
      }
      final Map<String, dynamic>? body = decoded is Map<String, dynamic>
          ? decoded
          : null;
      final String? serverMessage = body?['message']?.toString();
      final String? statusTeks = body?['status']?.toString().toLowerCase();
      final bool serverTolak =
          body?['success'] == false ||
          (statusTeks != null && statusTeks != 'success' && statusTeks != 'ok');
      final bool sukses =
          response.statusCode >= 200 &&
          response.statusCode < 300 &&
          !serverTolak;
      if (sukses) {
        final SharedPreferences prefs = await SharedPreferences.getInstance();
        await prefs.setString('username', username);
        AppSession.username = username;
        if (_profil != null) _profil!['username'] = username;
        message = 'Username berhasil diperbarui';
      } else {
        message = (serverMessage != null && serverMessage.trim().isNotEmpty)
            ? serverMessage.trim()
            : 'Gagal menyimpan username (HTTP ${response.statusCode}).';
      }
    } catch (_) {
      message = 'Gagal terhubung ke server.';
    } finally {
      if (ownsClient) client.close();
    }
    if (!mounted) return;
    setState(() => _isSavingCredential = false);
    _showMessage(message);
  }

  Future<void> _showEditPasswordDialog() async {
    final _PasswordResult? hasil = await showDialog<_PasswordResult>(
      context: context,
      builder: (BuildContext dialogContext) => const _PasswordDialog(),
    );
    if (hasil == null || !mounted) return;
    await _savePassword(hasil);
  }

  Future<void> _savePassword(_PasswordResult hasil) async {
    if (!mounted) return;
    setState(() => _isSavingCredential = true);
    try {
      final String username = _username == 'Belum tersedia'
          ? (AppSession.getUsername() ?? '')
          : _username;
      await ProfileCredentialService.update(
        username: username,
        oldPassword: hasil.oldPassword,
        newPassword: hasil.newPassword,
        confirmPassword: hasil.confirmPassword,
        client: widget.httpClient,
      );
      if (mounted) _showMessage('Password berhasil diperbarui');
    } on ProfileCredentialException catch (e) {
      if (mounted) _showMessage(e.message);
    } catch (_) {
      if (mounted) _showMessage('Gagal terhubung ke server.');
    } finally {
      if (mounted) setState(() => _isSavingCredential = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _showLogoutConfirmation() {
    showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('Konfirmasi'),
          content: const Text('Apakah Anda yakin ingin keluar?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Batal'),
            ),
            TextButton(
              onPressed: () async {
                await AppSession.clear();
                final prefs = await SharedPreferences.getInstance();
                await prefs.remove('laporan_tanggal');
                if (!dialogContext.mounted) return;
                Navigator.of(dialogContext).pop();
                if (!mounted) return;
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
                  (route) => false,
                );
              },
              child: const Text('Ya', style: TextStyle(color: Colors.red)),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: GlassAppBar(
        title: const Text('Profil'),
        actions: <Widget>[_buildTampilanToggle()],
      ),
      body: SafeArea(
        top: false,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (Widget child, Animation<double> animation) {
            return FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.02),
                  end: Offset.zero,
                ).animate(animation),
                child: child,
              ),
            );
          },
          child: KeyedSubtree(
            key: ValueKey<bool>(_isLanyard),
            child: _buildBody(),
          ),
        ),
      ),
    );
  }

  Widget _buildTampilanToggle() {
    final bool kartu = _isLanyard;
    return Padding(
      padding: const EdgeInsets.only(right: 12),
      child: GestureDetector(
        onTap: () => setState(() => _isLanyard = !_isLanyard),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: kartu
                  ? <Color>[AppColors.primary, AppColors.blue]
                  : <Color>[
                      Colors.white,
                      const Color(0xFFE7EAF3),
                      Colors.white,
                    ],
            ),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: Colors.white.withValues(alpha: 0.75)),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: AppColors.primary.withValues(alpha: kartu ? 0.32 : 0.12),
                blurRadius: 14,
                offset: const Offset(0, 5),
              ),
              BoxShadow(
                color: Colors.white.withValues(alpha: 0.9),
                blurRadius: 3,
                offset: const Offset(0, -1),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              AnimatedContainer(
                duration: const Duration(milliseconds: 260),
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: kartu
                      ? Colors.white.withValues(alpha: 0.24)
                      : AppColors.primary.withValues(alpha: 0.10),
                ),
                child: Icon(
                  kartu
                      ? Icons.visibility_off_outlined
                      : Icons.badge_outlined,
                  size: 15,
                  color: kartu ? Colors.white : AppColors.primary,
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(left: 7, right: 9),
                child: Text(
                  kartu ? 'Hide' : 'Show',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.2,
                    color: kartu ? Colors.white : AppColors.primary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 14),
            Text(
              'Memuat profil...',
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
          ],
        ),
      );
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.cloud_off_rounded,
                size: 46,
                color: AppColors.textSecondary,
              ),
              const SizedBox(height: 14),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13.5,
                  height: 1.4,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: 180,
                child: FilledButton.icon(
                  onPressed: _fetchProfil,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('Coba lagi'),
                ),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () async {
                  await AppSession.clear();
                  if (!mounted) return;
                  Navigator.of(context).pushAndRemoveUntil(
                    MaterialPageRoute<void>(
                      builder: (_) => const LoginScreen(),
                    ),
                    (route) => false,
                  );
                },
                child: const Text('Login ulang'),
              ),
            ],
          ),
        ),
      );
    }

    if (_isLanyard) return _buildLanyardView();

    return AppRefreshIndicator(
      onRefresh: _fetchProfil,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 26, horizontal: 16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(28),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: <Color>[
                    AppColors.primary.withValues(alpha: 0.10),
                    AppColors.blue.withValues(alpha: 0.05),
                    Colors.white.withValues(alpha: 0.75),
                  ],
                ),
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.14),
                  width: 1.2,
                ),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.10),
                    blurRadius: 22,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Column(
                children: [
                  _buildAvatar(),
                  const SizedBox(height: 12),
                  Semantics(
                    key: const Key('ubah-nama'),
                    button: true,
                    label: 'Ubah Nama',
                    child: InkWell(
                      onTap: _showEditNameDialog,
                      borderRadius: BorderRadius.circular(12),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Flexible(
                            child: Text(
                              _name,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.3,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          const Icon(
                            Icons.edit_outlined,
                            size: 17,
                            color: AppColors.primary,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.09),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: AppColors.primary.withValues(alpha: 0.16),
                      ),
                    ),
                    child: Text(
                      _displayJabatan,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),
            const Text(
              'INFORMASI KARYAWAN',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 10),
            SectionCard(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
              child: Column(
                children: [
                  InfoRow(
                    icon: Icons.apartment_rounded,
                    label: 'Nama Perusahaan',
                    value: _companyName,
                  ),
                  InfoRow(
                    icon: Icons.badge_outlined,
                    label: 'Kode Perusahaan',
                    value: _companyCode,
                  ),
                  _buildEmailRow(),
                  _buildUsernameRow(),
                  _buildPasswordRow(),
                  _buildPhoneRow(),
                  if (_tanggalLahir != 'Belum tersedia')
                    InfoRow(
                      icon: Icons.cake_outlined,
                      label: 'Tanggal Lahir',
                      value: _tanggalLahir,
                    ),
                  if (_divisi != 'Belum tersedia')
                    InfoRow(
                      icon: Icons.apartment_rounded,
                      label: 'Divisi',
                      value: _divisi,
                    ),
                  if (_departemen != 'Belum tersedia')
                    InfoRow(
                      icon: Icons.business_outlined,
                      label: 'Departemen',
                      value: _departemen,
                    ),
                  if (_posisi != 'Belum tersedia')
                    InfoRow(
                      icon: Icons.work_outline_rounded,
                      label: 'Posisi',
                      value: _posisi,
                    ),
                  if (_jabatanProfil != 'Belum tersedia')
                    InfoRow(
                      icon: Icons.badge_outlined,
                      label: 'Jabatan',
                      value: _jabatanProfil,
                      isLast: AppSession.isSuperAdmin,
                    ),
                  if (!AppSession.isSuperAdmin)
                    InfoRow(
                      icon: Icons.beach_access_outlined,
                      label: 'Sisa Kuota Cuti',
                      value: _leaveQuota,
                      valueColor: AppColors.primary,
                      isLast: true,
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // TOMBOL KELUAR (Dengan konfirmasi & hapus sesi)
            DangerButton(
              label: 'Keluar',
              icon: Icons.logout_rounded,
              onPressed: _showLogoutConfirmation,
            ),
            const SizedBox(height: 18),
            const Center(
              child: Text(
                'HRIS Dignity V2.9.6',
                style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLanyardView() {
    final Map<String, dynamic>? data = _profil;
    String idKaryawan = '';
    final String? employeeId = data?['employee_id']?.toString().trim();
    if (employeeId != null &&
        employeeId.isNotEmpty &&
        employeeId.toLowerCase() != 'null') {
      idKaryawan = '#$employeeId';
    } else {
      final int? fallback = AppSession.getEmployeeId();
      if (fallback != null && fallback > 0) idKaryawan = '#$fallback';
    }

    bool statusAktif = true;
    if (data != null) {
      final dynamic value =
          data['status_aktif'] ?? data['is_active'] ?? data['active'];
      if (value is bool) {
        statusAktif = value;
      } else if (value is num) {
        statusAktif = value == 1;
      } else {
        final String text = value?.toString().trim().toLowerCase() ?? '';
        if (text.isNotEmpty) {
          statusAktif = text == '1' ||
              text == 'true' ||
              text == 'aktif' ||
              text == 'active' ||
              text == 'yes';
        }
      }
    }

    final ProfileAvatarEntry? avatarEntry = ProfileAvatarCatalog.byId(
      _selectedAvatarId,
    );
    final ImageProvider? avatarProvider =
        _avatarProvider ??
        (avatarEntry == null ? null : AssetImage(avatarEntry.assetPath));
    String bersih(String value) => value == 'Belum tersedia' ? '' : value;

    return AppRefreshIndicator(
      onRefresh: _fetchProfil,
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
        child: Column(
          children: <Widget>[
            Container(
              clipBehavior: Clip.antiAlias,
              padding: const EdgeInsets.fromLTRB(12, 18, 12, 20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: <Color>[
                    Color(0xFFF8F9FD),
                    Color(0xFFE8EBF4),
                    Color(0xFFF7F5FF),
                  ],
                ),
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: Colors.white, width: 1.2),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.10),
                    blurRadius: 26,
                    offset: const Offset(0, 12),
                  ),
                  BoxShadow(
                    color: Colors.white.withValues(alpha: 0.9),
                    blurRadius: 6,
                    offset: const Offset(-2, -2),
                  ),
                ],
              ),
              child: Stack(
                children: <Widget>[
                  Positioned(
                    top: -50,
                    right: -70,
                    child: IgnorePointer(
                      child: Transform.rotate(
                        angle: -0.35,
                        child: Container(
                          width: 150,
                          height: 300,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: <Color>[
                                Colors.white.withValues(alpha: 0),
                                Colors.white.withValues(alpha: 0.55),
                                Colors.white.withValues(alpha: 0),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  LanyardCard(
                    nama: _name == 'Belum tersedia' ? 'Pengguna' : _name,
                    role: _displayJabatan,
                    companyName: _companyName,
                    companyCode: _companyCode,
                    email: bersih(_email),
                    username: bersih(_username),
                    divisi: bersih(_divisi),
                    departemen: bersih(_departemen),
                    idKaryawan: idKaryawan,
                    mobileNo: bersih(_phone),
                    statusAktif: statusAktif,
                    initials: _initials,
                    avatarProvider: avatarProvider,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 9,
              ),
              decoration: BoxDecoration(
                color: AppColors.surface.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: AppColors.border),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: AppColors.textPrimary.withValues(alpha: 0.04),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    Icons.touch_app_outlined,
                    size: 14,
                    color: AppColors.primary,
                  ),
                  SizedBox(width: 6),
                  Text(
                    'Mode Kartu • tekan Hide untuk mengubah data',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    LeaveBalanceService.quotaRevision.removeListener(_onQuotaRevision);
    super.dispose();
  }
}

class _PasswordResult {
  const _PasswordResult(
    this.oldPassword,
    this.newPassword,
    this.confirmPassword,
  );

  final String oldPassword;
  final String newPassword;
  final String confirmPassword;
}

class _PasswordDialog extends StatefulWidget {
  const _PasswordDialog();

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _oldPasswordController = TextEditingController();
  final TextEditingController _newPasswordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();

  @override
  void dispose() {
    _oldPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Ubah Password'),
      content: IntrinsicHeight(
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                AppTextField(
                  label: 'Password Lama',
                  hint: 'Masukkan password saat ini',
                  controller: _oldPasswordController,
                  obscureText: true,
                  prefixIcon: Icons.lock_outline_rounded,
                  validator: (String? value) => (value == null || value.isEmpty)
                      ? 'Password lama wajib diisi'
                      : null,
                ),
                const SizedBox(height: 14),
                AppTextField(
                  label: 'Password Baru',
                  hint: 'Minimal 6 karakter',
                  controller: _newPasswordController,
                  obscureText: true,
                  prefixIcon: Icons.lock_outline_rounded,
                  validator: (String? value) {
                    final String text = value ?? '';
                    if (text.isEmpty) return 'Password baru wajib diisi';
                    if (text.length < 6) {
                      return 'Password baru minimal 6 karakter';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 14),
                AppTextField(
                  label: 'Konfirmasi Password Baru',
                  hint: 'Ulangi password baru',
                  controller: _confirmPasswordController,
                  obscureText: true,
                  prefixIcon: Icons.lock_outline_rounded,
                  validator: (String? value) {
                    final String baru = _newPasswordController.text;
                    if ((value ?? '').isEmpty) {
                      return 'Konfirmasi password wajib diisi';
                    }
                    if (value != baru) return 'Konfirmasi password tidak cocok';
                    return null;
                  },
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            Navigator.of(context).pop(
              _PasswordResult(
                _oldPasswordController.text,
                _newPasswordController.text,
                _confirmPasswordController.text,
              ),
            );
          },
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}
