import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import '../screens/profil_screen.dart';
import '../services/app_session.dart';
import '../services/company_profile.dart';
import '../services/employee_request.dart';
import '../theme/app_theme.dart';
import 'profile_avatar_button.dart';

/// Kartu profil lengkap: data akun dan kepegawaian langsung tampil,
/// dengan ikon edit untuk membuka form perubahan data.
class ProfileInfoCard extends StatefulWidget {
  const ProfileInfoCard({
    super.key,
    this.isHr = false,
    this.isSuperAdmin = false,
    this.httpClient,
  });

  final bool isHr;
  final bool isSuperAdmin;
  final http.Client? httpClient;

  @override
  State<ProfileInfoCard> createState() => _ProfileInfoCardState();
}

class _ProfileInfoCardState extends State<ProfileInfoCard> {
  Map<String, dynamic> _data = const <String, dynamic>{};
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  Future<void> _fetch() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });
    final http.Client client = widget.httpClient ?? http.Client();
    try {
      await AppSession.ensureLoaded();
      final String? token = await AppSession.resolveToken();
      final int? employeeId = await AppSession.currentEmployeeId();
      final Uri url = employeeId == null
          ? EmployeeRequest.profileSelf()
          : EmployeeRequest.profile(employeeId);
      final http.Response response = await client
          .get(url, headers: ApiConfig.authHeaders(token))
          .timeout(const Duration(seconds: 20));
      if (!mounted) return;
      if (response.statusCode != 200) {
        setState(() {
          _error = 'Gagal memuat data profil.';
          _isLoading = false;
        });
        return;
      }
      final dynamic decoded = jsonDecode(response.body);
      final dynamic raw = decoded is Map<String, dynamic>
          ? (decoded['data'] ?? decoded['profil'] ?? decoded)
          : null;
      setState(() {
        _data = raw is Map<String, dynamic>
            ? raw
            : (raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{});
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Gagal terhubung ke server.';
        _isLoading = false;
      });
    } finally {
      if (widget.httpClient == null) client.close();
    }
  }

  String _teks(String key, [String fallback = '']) {
    final dynamic value = _data[key];
    final String text = (value ?? '').toString().trim();
    if (text.isEmpty || text.toLowerCase() == 'null') return fallback;
    return text;
  }

  String _pertama(List<String> keys, [String fallback = '']) {
    for (final String key in keys) {
      final String value = _teks(key);
      if (value.isNotEmpty) return value;
    }
    return fallback;
  }

  String get _nama {
    final String lengkap = _pertama(<String>['nama_lengkap', 'full_name']);
    if (lengkap.isNotEmpty) return lengkap;
    final String depan = _pertama(<String>['first_name']);
    final String belakang = _pertama(<String>['last_name']);
    final String gabung = '$depan $belakang'.trim();
    if (gabung.isNotEmpty) return gabung;
    return (AppSession.name ?? AppSession.username ?? 'Pengguna').trim();
  }

  String get _username =>
      _pertama(<String>['username', 'user_name']).isNotEmpty
          ? _pertama(<String>['username', 'user_name'])
          : (AppSession.username ?? '').trim();

  String get _peran {
    final String jabatan = _pertama(<String>[
      'effective_position',
      'position_name',
      'jabatan',
      'designation_title',
    ]);
    if (jabatan.isNotEmpty) return jabatan;
    if (widget.isSuperAdmin) return 'Super Admin';
    if (widget.isHr) return 'HR / Admin';
    if (AppSession.isLeader) return 'Head/Atasan Divisi';
    return 'Karyawan';
  }

  String get _perusahaan {
    final String nama = _pertama(<String>['company_name', 'nama_perusahaan']);
    if (nama.isNotEmpty) return nama;
    return CompanyProfile.current.name.trim();
  }

  Widget _chip(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }

  Widget _info(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 16, color: AppColors.primary),
          const SizedBox(width: 10),
          SizedBox(
            width: 104,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                height: 1.35,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bagian(String judul, List<Widget> isi) {
    if (isi.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const SizedBox(height: 10),
        Text(
          judul,
          style: const TextStyle(
            fontSize: 9.5,
            fontWeight: FontWeight.w800,
            letterSpacing: 1,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 2),
        ...isi,
      ],
    );
  }

  Widget _body() {
    if (_isLoading) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      );
    }
    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                _error!,
                style: const TextStyle(fontSize: 11.5, color: AppColors.danger),
              ),
            ),
            TextButton(onPressed: _fetch, child: const Text('Coba lagi')),
          ],
        ),
      );
    }

    final String email = _pertama(<String>['email']);
    final String phone =
        _pertama(<String>['phone', 'mobile_no', 'no_hp', 'whatsapp']);
    final String nik = _pertama(<String>['nik', 'nik_number']);
    final String divisi = _pertama(<String>['division_name', 'divisi']);
    final String departemen =
        _pertama(<String>['department_name', 'departemen']);
    final String status = _pertama(<String>['employment_status', 'status_kepegawaian']);
    final String bergabung = _pertama(<String>['join_date', 'tanggal_bergabung']);
    final String lahir = <String>[
      _pertama(<String>['birth_place']),
      _pertama(<String>['birth_date', 'tanggal_lahir']),
    ].where((String e) => e.isNotEmpty).join(', ');
    final String alamat = _pertama(<String>['address', 'alamat']);
    final String daruratNama =
        _pertama(<String>['emergency_contact_name', 'kontak_darurat_nama']);
    final String daruratHp =
        _pertama(<String>['emergency_contact_phone', 'kontak_darurat_hp']);
    final String bank = <String>[
      _pertama(<String>['bank_name']),
      _pertama(<String>['bank_account']),
    ].where((String e) => e.isNotEmpty).join(' • ');
    final String bpjs = <String>[
      if (_pertama(<String>['bpjs_kesehatan']).isNotEmpty)
        'Kes: ${_pertama(<String>['bpjs_kesehatan'])}',
      if (_pertama(<String>['bpjs_ketenagakerjaan']).isNotEmpty)
        'TK: ${_pertama(<String>['bpjs_ketenagakerjaan'])}',
    ].join(' • ');
    final String sisaCuti = _pertama(<String>['sisa_cuti', 'remaining_leave']);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _bagian('AKUN', <Widget>[
            if (_username.isNotEmpty)
              _info(Icons.alternate_email_rounded, 'Username', _username),
            if (email.isNotEmpty)
              _info(Icons.mail_outline_rounded, 'Email', email),
            if (phone.isNotEmpty)
              _info(Icons.phone_outlined, 'No. HP', phone),
          ]),
          _bagian('KEPEGAWAIAN', <Widget>[
            if (nik.isNotEmpty) _info(Icons.badge_outlined, 'NIK', nik),
            if (divisi.isNotEmpty)
              _info(Icons.account_tree_outlined, 'Divisi', divisi),
            if (departemen.isNotEmpty)
              _info(Icons.business_outlined, 'Departemen', departemen),
            if (status.isNotEmpty)
              _info(Icons.verified_user_outlined, 'Status', status),
            if (bergabung.isNotEmpty)
              _info(Icons.event_available_outlined, 'Bergabung', bergabung),
            if (sisaCuti.isNotEmpty)
              _info(Icons.beach_access_outlined, 'Sisa Cuti', sisaCuti),
          ]),
          _bagian('DATA PRIBADI', <Widget>[
            if (lahir.isNotEmpty)
              _info(Icons.cake_outlined, 'Lahir', lahir),
            if (alamat.isNotEmpty)
              _info(Icons.home_outlined, 'Alamat', alamat),
            if (daruratNama.isNotEmpty)
              _info(
                Icons.contact_emergency_outlined,
                'Darurat',
                <String>[daruratNama, daruratHp]
                    .where((String e) => e.isNotEmpty)
                    .join(' • '),
              ),
          ]),
          _bagian('LAINNYA', <Widget>[
            if (bank.isNotEmpty) _info(Icons.account_balance_outlined, 'Bank', bank),
            if (bpjs.isNotEmpty) _info(Icons.health_and_safety_outlined, 'BPJS', bpjs),
          ]),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final String nama = _nama;
    final String username = _username;
    final String perusahaan = _perusahaan;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.border),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x0A0F172A),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(gradient: AppColors.primaryGradient),
            child: Row(
              children: <Widget>[
                const ProfileAvatarButton(
                  standalone: false,
                  interactive: false,
                  size: 58,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        nama,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      if (username.isNotEmpty)
                        Text(
                          '@$username',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: Colors.white70,
                          ),
                        ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: <Widget>[
                          _chip(_peran, Colors.white),
                          if (perusahaan.isNotEmpty)
                            _chip(perusahaan, Colors.white),
                        ],
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Edit profil',
                  onPressed: () => Navigator.of(context).push<void>(
                    MaterialPageRoute<void>(
                      builder: (_) => const ProfilScreen(),
                    ),
                  ),
                  icon: const Icon(Icons.edit_outlined, color: Colors.white),
                ),
              ],
            ),
          ),
          _body(),
        ],
      ),
    );
  }
}
