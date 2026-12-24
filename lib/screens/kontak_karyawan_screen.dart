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

class KontakKaryawanScreen extends StatefulWidget {
  const KontakKaryawanScreen({super.key, this.httpClient});

  final http.Client? httpClient;

  @override
  State<KontakKaryawanScreen> createState() => _KontakKaryawanScreenState();
}

class _KontakKaryawanScreenState extends State<KontakKaryawanScreen> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  final ScrollController _scrollController = ScrollController();
  bool _tampilKeAtas = false;

  http.Client? _ownedClient;

  http.Client get _httpClient {
    if (widget.httpClient != null) return widget.httpClient!;
    return _ownedClient ??= http.Client();
  }

  String _query = '';
  String _companyName = CompanyConfig.namaPerusahaan;
  bool _isLoading = true;
  String? _error;
  List<KaryawanItem> _karyawan = const <KaryawanItem>[];

  @override
  void initState() {
    super.initState();
    _searchFocus.addListener(() {
      if (mounted) setState(() {});
    });
    _scrollController.addListener(() {
      final bool tampil =
          _scrollController.hasClients && _scrollController.offset > 240;
      if (tampil != _tampilKeAtas) setState(() => _tampilKeAtas = tampil);
    });
    _loadCompany();
    _fetchKaryawan();
  }

  @override
  void dispose() {
    _ownedClient?.close();
    _searchController.dispose();
    _searchFocus.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadCompany() async {
    final CompanyProfileData profil = await CompanyProfile.load();
    if (!mounted) return;
    setState(() {
      _companyName = profil.name;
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
        _karyawan = const <KaryawanItem>[];
        _isLoading = false;
        _error = e.message;
      });
    } catch (_) {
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

  String _inisial(String name) {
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

  Widget _buildKartu(KaryawanItem item) {
    final ProfileAvatarEntry katalog = _avatarCatalog(item);
    final ImageProvider avatar =
        _avatarProvider(item) ?? AssetImage(katalog.assetPath);
    final String nama =
        item.namaLengkap.trim().isEmpty ? item.username : item.namaLengkap;
    final String penempatan = <String>[
      if (item.departemen.isNotEmpty) item.departemen,
      if (item.divisi.isNotEmpty) item.divisi,
    ].join(' • ');
    final bool bisaChat = item.mobileNo.trim().isNotEmpty;

    void chat() => WhatsAppHelper.openChat(
          context,
          phone: item.mobileNo,
          message: 'Halo $nama, ',
        );

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: bisaChat ? chat : null,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
            child: Row(
              children: <Widget>[
                ClipOval(
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: Image(
                      image: avatar,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Container(
                        alignment: Alignment.center,
                        color: AppColors.primary.withValues(alpha: 0.1),
                        child: Text(
                          _inisial(nama),
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Flexible(
                            child: Text(
                              nama,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              item.roleLabel,
                              style: const TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (item.username.isNotEmpty)
                        Text(
                          '@${item.username}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      if (penempatan.isNotEmpty)
                        Text(
                          penempatan,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      if (bisaChat)
                        Text(
                          item.mobileNo,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                    ],
                  ),
                ),
                if (bisaChat)
                  IconButton(
                    tooltip: 'Chat WhatsApp',
                    onPressed: chat,
                    icon: const Icon(Icons.chat_outlined, size: 20),
                    color: AppColors.primary,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
  @override
  Widget build(BuildContext context) {
    final List<KaryawanItem> tampil = _filtered;
    final bool sempit = MediaQuery.sizeOf(context).width < 420;
    return Scaffold(
      appBar: const GlassAppBar(title: Text('Hubungi Karyawan')),
      floatingActionButton: _tampilKeAtas
          ? FloatingActionButton.small(
              tooltip: 'Kembali ke atas',
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              onPressed: () => _scrollController.animateTo(
                0,
                duration: const Duration(milliseconds: 320),
                curve: Curves.easeOutCubic,
              ),
              child: const Icon(Icons.arrow_upward_rounded),
            )
          : null,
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
                    _searchField(),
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
                                  : _daftarKaryawan(tampil),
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

  BoxDecoration _skeletonBar() {
    return BoxDecoration(
      color: AppColors.border.withValues(alpha: 0.55),
      borderRadius: BorderRadius.circular(6),
    );
  }

  Widget _skeleton() {
    return ListView(
      physics: const NeverScrollableScrollPhysics(),
      children: <Widget>[
        for (int i = 0; i < 6; i++)
          Container(
            height: 68,
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.field,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: <Widget>[
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.border.withValues(alpha: 0.6),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Container(
                        width: 140,
                        height: 11,
                        decoration: _skeletonBar(),
                      ),
                      const SizedBox(height: 7),
                      Container(
                        width: 90,
                        height: 8,
                        decoration: _skeletonBar(),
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
  Widget _searchField() {
    final bool fokus = _searchFocus.hasFocus;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: fokus ? AppColors.primary : AppColors.border,
          width: fokus ? 1.4 : 1,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: (fokus ? AppColors.primary : AppColors.textPrimary)
                .withValues(alpha: fokus ? 0.14 : 0.04),
            blurRadius: fokus ? 18 : 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: <Widget>[
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: 34,
            height: 34,
            margin: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: fokus ? 0.16 : 0.10),
              borderRadius: BorderRadius.circular(11),
            ),
            child: const Icon(
              Icons.search_rounded,
              size: 19,
              color: AppColors.primary,
            ),
          ),
          Expanded(
            child: TextField(
              controller: _searchController,
              focusNode: _searchFocus,
              onChanged: (String value) => setState(() => _query = value),
              textInputAction: TextInputAction.search,
              decoration: const InputDecoration(
                hintText: 'Cari nama, username, atau No. HP karyawan...',
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
                isDense: true,
                contentPadding: EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ),
          if (_query.isNotEmpty)
            IconButton(
              tooltip: 'Bersihkan pencarian',
              onPressed: () {
                _searchController.clear();
                setState(() => _query = '');
              },
              icon: const Icon(Icons.close_rounded, size: 18),
            ),
        ],
      ),
    );
  }

  Widget _daftarKaryawan(List<KaryawanItem> tampil) {
    return ListView.separated(
      controller: _scrollController,
      padding: const EdgeInsets.only(bottom: 90),
      itemCount: tampil.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (BuildContext context, int index) {
        final KaryawanItem item = tampil[index];
        final int delay = (index > 6 ? 6 : index) * 40;
        return TweenAnimationBuilder<double>(
          key: ValueKey<int>(item.id),
          tween: Tween<double>(begin: 0, end: 1),
          duration: Duration(milliseconds: 220 + delay),
          curve: Curves.easeOutCubic,
          builder: (BuildContext context, double value, Widget? child) {
            return Opacity(
              opacity: value,
              child: Transform.translate(
                offset: Offset(0, (1 - value) * 12),
                child: child,
              ),
            );
          },
          child: _buildKartu(item),
        );
      },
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
