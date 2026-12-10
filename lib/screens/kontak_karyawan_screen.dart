import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import '../config/avatar_catalog.dart';
import '../config/company_config.dart';
import '../services/company_profile.dart';
import '../services/karyawan_service.dart';
import '../theme/app_theme.dart';
import '../utils/whatsapp_helper.dart';
import '../widgets/app_refresh_indicator.dart';
import '../widgets/glass_app_bar.dart';
import '../widgets/lanyard_card.dart';

class KontakKaryawanScreen extends StatefulWidget {
  const KontakKaryawanScreen({super.key, this.httpClient});

  final http.Client? httpClient;

  @override
  State<KontakKaryawanScreen> createState() => _KontakKaryawanScreenState();
}

class _KontakKaryawanScreenState extends State<KontakKaryawanScreen> {
  final TextEditingController _searchController = TextEditingController();

  http.Client? _ownedClient;

  http.Client get _httpClient {
    if (widget.httpClient != null) return widget.httpClient!;
    return _ownedClient ??= http.Client();
  }

  String _query = '';
  String _companyName = CompanyConfig.namaPerusahaan;
  String _companyCode = CompanyConfig.namaPerusahaan;
  bool _isLoading = true;
  String? _error;
  List<KaryawanItem> _karyawan = const <KaryawanItem>[];

  @override
  void initState() {
    super.initState();
    _loadCompany();
    _fetchKaryawan();
  }

  @override
  void dispose() {
    _ownedClient?.close();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadCompany() async {
    final CompanyProfileData profil = await CompanyProfile.load();
    if (!mounted) return;
    setState(() {
      _companyName = profil.name;
      _companyCode = profil.code.trim().isEmpty ? profil.name : profil.code;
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
    } on KaryawanServiceException {
      if (!mounted) return;
      setState(() {
        _karyawan = const <KaryawanItem>[];
        _isLoading = false;
        _error = 'Gagal memuat daftar karyawan.';
      });
    }
  }

  List<KaryawanItem> get _filtered {
    final String keyword = _query.trim().toLowerCase();
    if (keyword.isEmpty) return _karyawan;
    return _karyawan
        .where(
          (KaryawanItem item) =>
              item.namaLengkap.toLowerCase().contains(keyword) ||
              item.username.toLowerCase().contains(keyword) ||
              item.mobileNo.toLowerCase().contains(keyword),
        )
        .toList();
  }

  String _initials(String nama) {
    final List<String> bagian = nama
        .trim()
        .split(RegExp(r'\s+'))
        .where((String value) => value.isNotEmpty)
        .toList();
    if (bagian.isEmpty) return 'K';
    if (bagian.length == 1) return bagian.first.substring(0, 1).toUpperCase();
    return '${bagian.first.substring(0, 1)}${bagian.last.substring(0, 1)}'
        .toUpperCase();
  }

  ProfileAvatarEntry _avatarCatalog(KaryawanItem item) {
    final String nama = item.namaLengkap.trim().toLowerCase();
    for (final ProfileAvatarEntry entry in ProfileAvatarCatalog.all) {
      final String depan = entry.name.toLowerCase();
      if (nama.startsWith(depan) || nama.contains(' $depan')) return entry;
    }
    final int index = item.id > 0
        ? item.id % ProfileAvatarCatalog.all.length
        : item.username.hashCode.abs() % ProfileAvatarCatalog.all.length;
    return ProfileAvatarCatalog.all[index];
  }

  ImageProvider? _avatarProvider(KaryawanItem item) {
    final String value = item.avatar.trim();
    if (value.isEmpty) return null;
    if (value.startsWith('data:image/')) {
      final int comma = value.indexOf(',');
      if (comma < 0) return null;
      try {
        return MemoryImage(base64Decode(value.substring(comma + 1)));
      } catch (_) {
        return null;
      }
    }
    if (value.startsWith('http://') || value.startsWith('https://')) {
      return NetworkImage(value);
    }
    if (value.startsWith('assets/')) return AssetImage(value);
    final String? managed = ApiConfig.managedRelativePath(value);
    if (managed != null) {
      return NetworkImage(ApiConfig.lampiranProxyUrl(managed));
    }
    final String fileName = value.split('/').last;
    return NetworkImage(
      ApiConfig.secureWebUrl('https://hris.deswaintegragroup.id/hris/uploads/$fileName'),
    );
  }

  Widget _buildKartu(KaryawanItem item) {
    final bool punyaNoHp = item.mobileNo.isNotEmpty;
    final ProfileAvatarEntry katalog = _avatarCatalog(item);
    final ImageProvider avatar =
        _avatarProvider(item) ?? AssetImage(katalog.assetPath);
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          LanyardCard(
            nama: item.namaLengkap.isEmpty ? 'Tanpa Nama' : item.namaLengkap,
            role: item.displayJabatan,
            companyName: _companyName,
            companyCode: _companyCode,
            email: item.email,
            username: item.username,
            divisi: item.divisi,
            departemen: item.departemen,
            idKaryawan: item.id > 0 ? '#${item.id}' : '',
            mobileNo: item.mobileNo,
            statusAktif: item.statusAktif,
            initials: _initials(item.namaLengkap),
            avatarProvider: avatar,
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: punyaNoHp
                  ? () => WhatsAppHelper.openChat(
                        context,
                        phone: item.mobileNo,
                        message: 'Halo ${item.namaLengkap}, ',
                      )
                  : null,
              icon: const Icon(Icons.chat_bubble_outline, size: 17),
              label: const Text('Chat WhatsApp'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(46),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
  @override
  @override
  Widget build(BuildContext context) {
    final List<KaryawanItem> tampil = _filtered;
    final bool sempit = MediaQuery.sizeOf(context).width < 420;
    return Scaffold(
      appBar: const GlassAppBar(title: Text('Hubungi Karyawan')),
      body: SafeArea(
        top: false,
        child: AppRefreshIndicator(
          onRefresh: _fetchKaryawan,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  sempit ? 14 : 20,
                  12,
                  sempit ? 14 : 20,
                  0,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _header(),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _searchController,
                      onChanged: (String value) =>
                          setState(() => _query = value),
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        hintText: 'Cari nama, username, atau No. HP karyawan...',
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
                    const SizedBox(height: 14),
                    Row(
                      children: <Widget>[
                        const Expanded(
                          child: Text(
                            'Daftar Karyawan',
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '${tampil.length}',
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Expanded(
                      child: _isLoading
                          ? _skeleton()
                          : _error != null
                              ? _errorState()
                              : tampil.isEmpty
                                  ? _emptyState()
                                  : ListView.builder(
                                      padding: const EdgeInsets.only(bottom: 24),
                                      itemCount: tampil.length,
                                      itemBuilder:
                                          (BuildContext context, int index) =>
                                              _buildKartu(tampil[index]),
                                    ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _skeleton() {
    return ListView(
      physics: const NeverScrollableScrollPhysics(),
      children: <Widget>[
        for (int i = 0; i < 2; i++)
          Container(
            height: 360,
            margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(
              color: AppColors.field,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.border),
            ),
          ),
      ],
    );
  }

  Widget _errorState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: AppColors.danger.withValues(alpha: 0.08),
              shape: BoxShape.circle,
              border: Border.all(
                color: AppColors.danger.withValues(alpha: 0.25),
              ),
            ),
            child: const Icon(
              Icons.cloud_off_rounded,
              color: AppColors.danger,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            _error ?? 'Gagal memuat daftar karyawan.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _fetchKaryawan,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Coba lagi'),
          ),
        ],
      ),
    );
  }

  Widget _emptyState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: AppColors.field,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.border),
            ),
            child: const Icon(
              Icons.people_outline_rounded,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            _karyawan.isEmpty
                ? 'Belum ada karyawan untuk dihubungi.'
                : 'Tidak ada karyawan yang cocok.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
  Widget _header() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: AppColors.primaryGradient,
        borderRadius: BorderRadius.circular(20),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.22),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.25),
              ),
            ),
            child: const Icon(
              Icons.people_alt_rounded,
              color: Colors.white,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text(
                  'Direktori Karyawan',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${_karyawan.length} karyawan • $_companyName',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
