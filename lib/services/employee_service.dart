import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import 'app_session.dart';

class EmployeeServiceException implements Exception {
  const EmployeeServiceException(this.message);

  final String message;

  @override
  String toString() => message;
}

class EmployeeService {
  const EmployeeService._();

  static Future<String> update({
    required int id,
    required int employeeId,
    required int userId,
    required String namaLengkap,
    required String username,
    required String email,
    required String mobileNo,
    required bool statusAktif,
    String? gender,
    String password = '',
    String? jabatan,
    String? posisi,
    String? divisi,
    String? departemen,
    int? divisionId,
    int? departmentId,
    int? designationId,
    String? positionName,
    String? nik,
    String? tanggalLahir,
    String? kontakDaruratNama,
    String? kontakDaruratHp,
    http.Client? client,
  }) async {
    final http.Client httpClient = client ?? http.Client();
    final Map<String, dynamic> body = <String, dynamic>{
      'action': 'update',
      'id': id,
      'employee_id': employeeId,
      'user_id': userId,
      'nama_lengkap': namaLengkap.trim(),
      'username': username.trim(),
      'user_name': username.trim(),
      'email': email.trim(),
      'mobile_no': mobileNo.trim(),
      if (gender != null && gender.trim().isNotEmpty) 'gender': gender.trim(),
      'status': statusAktif ? '1' : '0',
      if (password.trim().isNotEmpty) 'password': password,
      if (jabatan != null) 'jabatan': jabatan.trim(),
      if (posisi != null) 'posisi': posisi.trim(),
      if (divisi != null) 'divisi': divisi.trim(),
      if (departemen != null) 'departemen': departemen.trim(),
      if (divisionId != null && divisionId > 0) 'division_id': divisionId,
      if (departmentId != null && departmentId > 0) 'department_id': departmentId,
      if (designationId != null && designationId > 0)
        'designation_id': designationId,
      if (positionName != null && positionName.trim().isNotEmpty)
        'position_name': positionName.trim(),
      if (nik != null) 'nik': nik.trim(),
      if (tanggalLahir != null) 'birth_date': tanggalLahir.trim(),
      if (kontakDaruratNama != null)
        'emergency_contact_name': kontakDaruratNama.trim(),
      if (kontakDaruratHp != null)
        'emergency_contact_phone': kontakDaruratHp.trim(),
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
        throw EmployeeServiceException(
          serverMessage != null && serverMessage.isNotEmpty
              ? serverMessage
              : 'Gagal memperbarui karyawan (HTTP ${response.statusCode}).',
        );
      }
      return serverMessage != null && serverMessage.isNotEmpty
          ? serverMessage
          : 'Data karyawan berhasil diperbarui.';
    } on EmployeeServiceException {
      rethrow;
    } catch (_) {
      throw const EmployeeServiceException('Gagal terhubung ke server.');
    }
  }
}
