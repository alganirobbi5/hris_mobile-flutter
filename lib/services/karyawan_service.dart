import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import 'app_session.dart';

class KaryawanServiceException implements Exception {
  const KaryawanServiceException(this.message);

  final String message;

  @override
  String toString() => message;
}

class KaryawanItem {
  const KaryawanItem({
    required this.id,
    required this.username,
    required this.namaLengkap,
    required this.email,
    required this.mobileNo,
    required this.statusAktif,
    this.role = '',
    this.isLeader = false,
    this.userId = 0,
    this.avatar = '',
    this.jabatan = '',
    this.divisi = '',
    this.departemen = '',
    this.posisi = '',
    this.departmentId = 0,
    this.divisionId = 0,
    this.designationId = 0,
    this.nik = '',
    this.birthDate = '',
    this.jenisKelamin = '',
    this.tanggalBergabung = '',
    this.emergencyContactName = '',
    this.emergencyContactPhone = '',
    this.locationLocked,
    this.lockedLocationId,
  });

  final int id;
  final String username;
  final String namaLengkap;
  final String email;
  final String mobileNo;
  final bool statusAktif;
  final String role;
  final bool isLeader;
  final int userId;
  final String avatar;
  final String jabatan;
  final String divisi;
  final String departemen;
  final String posisi;
  final int departmentId;
  final int divisionId;
  final int designationId;
  final String nik;
  final String birthDate;
  final String jenisKelamin;
  final String tanggalBergabung;
  final String emergencyContactName;
  final String emergencyContactPhone;

  /// true = absen dikunci ke koordinat kantor, false = bebas,
  /// null = ikut pengaturan perusahaan.
  final bool? locationLocked;

  /// ID lokasi kantor tempat absen dikunci (null = tidak dikunci ke lokasi).
  final int? lockedLocationId;

  KaryawanItem copyWith({bool? statusAktif, String? avatar}) {
    return KaryawanItem(
      id: id,
      username: username,
      namaLengkap: namaLengkap,
      email: email,
      mobileNo: mobileNo,
      statusAktif: statusAktif ?? this.statusAktif,
      role: role,
      isLeader: isLeader,
      userId: userId,
      avatar: avatar ?? this.avatar,
      jabatan: jabatan,
      divisi: divisi,
      departemen: departemen,
      posisi: posisi,
      departmentId: departmentId,
      divisionId: divisionId,
      designationId: designationId,
      nik: nik,
      birthDate: birthDate,
      jenisKelamin: jenisKelamin,
      tanggalBergabung: tanggalBergabung,
      emergencyContactName: emergencyContactName,
      emergencyContactPhone: emergencyContactPhone,
      locationLocked: locationLocked,
      lockedLocationId: lockedLocationId,
    );
  }

  String get displayJabatan {
    final String posisiText = posisi.trim();
    final String jabatanText = jabatan.trim();
    final String roleText = role.trim().toLowerCase();
    final String kustom = <String>[posisiText, jabatanText].firstWhere(
      (String value) => value.isNotEmpty && value.toLowerCase() != 'employee',
      orElse: () => '',
    );
    if (kustom.isNotEmpty) return kustom;
    if (isLeader || roleText == 'leader') return 'Head/Atasan Divisi';
    if (roleText == 'hr' ||
        roleText == 'super_admin' ||
        roleText == 'superadmin') {
      return 'HR';
    }
    return 'EMPLOYEE';
  }

  String get jabatanTampil => displayJabatan;

  String get roleLabel {
    final String value = role.trim().toLowerCase();
    if (isLeader || value == 'leader') return 'Head/Atasan Divisi';
    if (value == 'hr' || value == 'admin') return 'HR';
    if (value == 'super_admin' || value == 'superadmin') return 'SUPER ADMIN';
    return 'EMPLOYEE';
  }

  static KaryawanItem fromJson(Map<String, dynamic> json) {
    final String firstName = _text(json['first_name']);
    final String lastName = _text(json['last_name']);
    final String fallbackNama = '$firstName $lastName'.trim();
    final String nama = _text(
      json['nama_lengkap'] ?? json['full_name'] ?? json['name'],
    );
    final String statusText = _text(
      json['status_aktif'] ?? json['is_active'] ?? json['active'] ?? json['status'],
    ).toLowerCase();
    final dynamic statusValue =
        json['is_active'] ?? json['active'] ?? json['status_aktif'] ?? json['status'];
    // employees.php mengirim division_name/department_name; "-" berarti kosong.
    final String divisi = _text(
      json['divisi'] ?? json['division'] ?? json['division_name'],
    );
    final String departemen = _text(
      json['departemen'] ??
          json['department'] ??
          json['dept'] ??
          json['department_name'],
    );

    return KaryawanItem(
      id: _int(json['employee_id'] ?? json['id'] ?? json['user_id']) ?? 0,
      username: _text(json['username'] ?? json['user_name']),
      namaLengkap: nama.isNotEmpty
          ? nama
          : (fallbackNama.isNotEmpty ? fallbackNama : _text(json['nama'])),
      email: _text(json['email']),
      mobileNo: _text(
        json['mobile_no'] ?? json['no_hp'] ?? json['phone'] ?? json['whatsapp'],
      ),
      statusAktif: statusValue is bool
          ? statusValue
          : statusText.isEmpty ||
              const <String>['1', 'true', 'active', 'aktif', 'yes']
                  .contains(statusText),
      role: _text(
        json['role'] ??
            json['jabatan'] ??
            json['designation_name'] ??
            json['position'],
      ),
      jabatan: _text(
        json['designation_name'] ??
            json['jabatan'] ??
            json['position'] ??
            json['department'] ??
            json['divisi'],
      ),
      divisi: divisi == '-' ? '' : divisi,
      departemen: departemen == '-' ? '' : departemen,
      posisi: _text(json['posisi'] ?? json['position'] ?? json['nama_posisi']),
      departmentId: _int(json['department_id'] ?? json['departemen_id']) ?? 0,
      divisionId: _int(json['division_id'] ?? json['divisi_id']) ?? 0,
      designationId: _int(json['designation_id'] ?? json['jabatan_id']) ?? 0,
      nik: _text(
        json['nik'] ??
            json['NIK'] ??
            json['nik_number'] ??
            json['ktp_number'] ??
            json['no_ktp'],
      ),
      birthDate: _text(json['birth_date'] ?? json['tanggal_lahir']),
      jenisKelamin: _text(json['jenis_kelamin'] ?? json['gender']),
      tanggalBergabung: _text(
        json['tanggal_bergabung'] ?? json['join_date'] ?? json['joined_at'],
      ),
      emergencyContactName: _text(
        json['emergency_contact_name'] ?? json['kontak_darurat_nama'],
      ),
      emergencyContactPhone: _text(
        json['emergency_contact_phone'] ?? json['kontak_darurat_hp'],
      ),
      avatar: _text(
        json['avatar'] ??
            json['avatar_url'] ??
            json['profile_photo'] ??
            json['photo'] ??
            json['foto'] ??
            json['image'],
      ),
      isLeader: _bool(
        json['is_leader'] ??
            json['is_leave_leader'] ??
            json['leader'] ??
            json['isLeader'],
      ),
      locationLocked: json['location_locked'] == null
          ? null
          : _bool(json['location_locked']),
      lockedLocationId: _int(json['locked_location_id']),
      userId: _int(
            json['user_id'] ?? json['employee_id'] ?? json['id'],
          ) ??
          0,
    );
  }

  static String _text(dynamic value) {
    if (value == null) return '';
    final String text = value.toString().trim();
    return text.toLowerCase() == 'null' ? '' : text;
  }

  static int? _int(dynamic value) {
    if (value is int) return value;
    return int.tryParse(_text(value));
  }

  static bool _bool(dynamic value) {
    if (value is bool) return value;
    if (value is num) return value == 1;
    final String text = _text(value).toLowerCase();
    return text == '1' || text == 'true' || text == 'yes';
  }
}

class KaryawanService {
  const KaryawanService._();

  static Future<List<KaryawanItem>> fetchAll({http.Client? client}) async {
    final bool ownsClient = client == null;
    final http.Client httpClient = client ?? http.Client();
    try {
      final String? token = await AppSession.resolveToken();
      String? lastError;
      for (final String endpoint in const <String>[
        'employees.php',
        'kontak_karyawan.php',
      ]) {
        try {
          final http.Response response = await httpClient
              .get(
                ApiConfig.uri(endpoint),
                headers: ApiConfig.authHeaders(token),
              )
              .timeout(const Duration(seconds: 20));
          if (response.statusCode != 200) {
            lastError =
                'Gagal memuat daftar karyawan (HTTP ${response.statusCode}).';
            continue;
          }
          final dynamic decoded = jsonDecode(response.body);
          dynamic raw = decoded;
          if (decoded is Map<String, dynamic>) {
            raw = decoded['data'] ?? decoded['employees'] ?? decoded['result'];
          }
          if (raw is! List) {
            lastError = 'Format data karyawan tidak valid.';
            continue;
          }
          return raw
              .whereType<Map<String, dynamic>>()
              .map(KaryawanItem.fromJson)
              .where((KaryawanItem item) => item.id > 0)
              .toList();
        } on KaryawanServiceException catch (e) {
          lastError = e.message;
        } catch (_) {
          lastError = 'Gagal terhubung ke server.';
        }
      }
      throw KaryawanServiceException(
        lastError ?? 'Gagal memuat daftar karyawan.',
      );
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  static Future<String> update({
    required int employeeId,
    required String namaLengkap,
    required String username,
    required String email,
    required String mobileNo,
    required bool statusAktif,
    http.Client? client,
  }) async {
    final http.Client httpClient = client ?? http.Client();
    final Map<String, dynamic> body = <String, dynamic>{
      'action': 'update',
      'employee_id': employeeId,
      'id': employeeId,
      'nama_lengkap': namaLengkap.trim(),
      'username': username.trim(),
      'user_name': username.trim(),
      'email': email.trim(),
      'mobile_no': mobileNo.trim(),
      'status': statusAktif ? '1' : '0',
    };
    try {
      final String? token = await AppSession.resolveToken();
      final http.Response response = await httpClient
          .post(
            ApiConfig.uri('employees.php'),
            headers: ApiConfig.authHeaders(token),
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 20));

      dynamic decoded;
      try {
        decoded = jsonDecode(response.body);
      } on FormatException {
        decoded = null;
      }
      final Map<String, dynamic>? envelope = decoded is Map<String, dynamic>
          ? decoded
          : null;
      final String? serverMessage = envelope?['message']?.toString().trim();
      final String? statusText = envelope?['status']?.toString().toLowerCase();
      final bool rejected = envelope?['success'] == false ||
          (statusText != null &&
              statusText != 'success' &&
              statusText != 'ok' &&
              statusText != '1' &&
              statusText != 'true');
      final bool sukses = response.statusCode >= 200 &&
          response.statusCode < 300 &&
          !rejected;
      if (!sukses) {
        throw KaryawanServiceException(
          serverMessage != null && serverMessage.isNotEmpty
              ? serverMessage
              : 'Gagal memperbarui karyawan (HTTP ${response.statusCode}).',
        );
      }
      return serverMessage != null && serverMessage.isNotEmpty
          ? serverMessage
          : 'Data karyawan berhasil diperbarui.';
    } on KaryawanServiceException {
      rethrow;
    } catch (_) {
      throw const KaryawanServiceException('Gagal terhubung ke server.');
    }
  }
}
