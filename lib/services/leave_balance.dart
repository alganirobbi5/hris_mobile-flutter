import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import 'app_session.dart';
import 'employee_request.dart';

class MyLeaveQuota {
  const MyLeaveQuota({
    required this.remainingDays,
    this.username = '',
    this.namaLengkap = '',
    this.employeeId = 0,
    this.entitlementYear = 0,
    this.entitledDays = 0,
  });

  final double remainingDays;
  final String username;
  final String namaLengkap;
  final int employeeId;
  final int entitlementYear;
  final double entitledDays;

  static MyLeaveQuota? tryParse(
    Map<String, dynamic> json, {
    int? fallbackEmployeeId,
  }) {
    double? remaining;
    for (final String key in const <String>[
      'remaining_days',
      'sisa_kuota_cuti',
      'sisa_cuti',
      'kuota_cuti',
      'leave_quota',
      'sisa_kuota',
      'remaining_leave',
      'remaining_leav',
      'sisa_hari_cuti',
    ]) {
      remaining = _toDouble(json[key]);
      if (remaining != null) break;
    }
    if (remaining == null) return null;

    return MyLeaveQuota(
      remainingDays: remaining,
      username: _text(
        json['username'] ?? json['user_name'] ?? json['nama_username'],
      ),
      namaLengkap: _text(
        json['full_name'] ??
            json['nama_lengkap'] ??
            json['display_name'] ??
            json['nama'],
      ),
      employeeId: _int(json['employee_id'] ?? json['id'] ?? json['id_employee']) ??
          fallbackEmployeeId ??
          0,
      entitlementYear:
          _int(json['entitlement_year'] ?? json['tahun']) ?? DateTime.now().year,
      entitledDays: _toDouble(
            json['entitled_days'] ?? json['kuota_tahunan'] ?? json['total_kuota'],
          ) ??
          remaining,
    );
  }

  static String formatHari(num value) {
    final String text = value
        .toStringAsFixed(2)
        .replaceAll(RegExp(r'0+$'), '')
        .replaceAll(RegExp(r'\.$'), '');
    return '$text Hari';
  }

  static double? _toDouble(dynamic value) {
    if (value is num) return value.toDouble();
    if (value == null) return null;
    return double.tryParse(value.toString().trim());
  }

  static int? _int(dynamic value) {
    if (value is int) return value;
    return int.tryParse(value?.toString().trim() ?? '');
  }

  static String _text(dynamic value) =>
      value == null ? '' : value.toString().trim();
}

class LeaveBalanceResult {
  const LeaveBalanceResult({
    required this.employeeId,
    required this.entitlementYear,
    required this.entitledDays,
    required this.remainingDays,
  });

  factory LeaveBalanceResult.fromJson(Map<String, dynamic> json) {
    return LeaveBalanceResult(
      employeeId: (json['employee_id'] is int
          ? json['employee_id'] as int
          : int.tryParse(json['employee_id']?.toString() ?? '') ?? 0),
      entitlementYear: (json['entitlement_year'] is int
          ? json['entitlement_year'] as int
          : int.tryParse(json['entitlement_year']?.toString() ?? '') ?? 0),
      entitledDays: (json['entitled_days'] is num
          ? json['entitled_days'] as num
          : num.tryParse(json['entitled_days']?.toString() ?? '') ?? 0)
          .toDouble(),
      remainingDays: (json['remaining_days'] is num
          ? json['remaining_days'] as num
          : num.tryParse(json['remaining_days']?.toString() ?? '') ?? 0)
          .toDouble(),
    );
  }

  final int employeeId;
  final int entitlementYear;
  final double entitledDays;
  final double remainingDays;
}

class LeaveEmployeeError {
  static String? message;
}

class LeaveBalanceService {
  const LeaveBalanceService._();

  static String? lastError;

  /// Nilai kuota terakhir yang berhasil diambil dari database. Dipakai bersama
  /// oleh LayananCutiScreen dan ProfilScreen agar angkanya selalu konsisten.
  static MyLeaveQuota? lastQuota;
  static final ValueNotifier<int> quotaRevision = ValueNotifier<int>(0);

  static void applyQuota(MyLeaveQuota? quota) {
    lastQuota = quota;
    quotaRevision.value++;
  }

  static void refresh() => quotaRevision.value++;

  static Future<MyLeaveQuota?> fetchMine({
    http.Client? client,
    int? employeeId,
  }) async {
    final bool ownsClient = client == null;
    final http.Client httpClient = client ?? http.Client();
    lastError = null;
    try {
      final String? token = await AppSession.resolveToken();
      final int? id = employeeId ?? await AppSession.currentEmployeeId();
      final Map<String, String> headers = ApiConfig.authHeaders(token);

      MyLeaveQuota? result = await _fetchQuotaFrom(
        httpClient,
        ApiConfig.uri('my_leave_quota.php').replace(
          queryParameters:
              id == null ? null : <String, String>{'employee_id': '$id'},
        ),
        headers,
        id,
      );

      if (result == null && id != null) {
        result = await _fetchQuotaFrom(
          httpClient,
          EmployeeRequest.profile(id),
          headers,
          id,
        );
      }

      if (result == null && id != null) {
        result = await _fetchFromEmployeeList(httpClient, headers, id);
      }

      if (result == null) {
        lastError ??= 'Data kuota cuti belum tersedia';
      } else {
        applyQuota(result);
      }
      return result;
    } catch (e) {
      lastError = 'Gagal terhubung ke server: $e';
      return null;
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  static Future<MyLeaveQuota?> _fetchQuotaFrom(
    http.Client httpClient,
    Uri uri,
    Map<String, String> headers,
    int? fallbackId,
  ) async {
    try {
      final http.Response response = await httpClient
          .get(uri, headers: headers)
          .timeout(ApiConfig.requestTimeout);
      if (response.statusCode != 200) return null;
      final Map<String, dynamic>? data = _extractMap(jsonDecode(response.body));
      if (data == null) return null;

      final dynamic nested = data['quota'] ??
          data['leave_balance'] ??
          data['balance'] ??
          data['kuota_cuti'];
      final Map<String, dynamic> target = nested is Map<String, dynamic>
          ? <String, dynamic>{...data, ...nested}
          : data;
      return MyLeaveQuota.tryParse(target, fallbackEmployeeId: fallbackId);
    } catch (_) {
      return null;
    }
  }

  static Future<MyLeaveQuota?> _fetchFromEmployeeList(
    http.Client httpClient,
    Map<String, String> headers,
    int employeeId,
  ) async {
    try {
      final http.Response response = await httpClient
          .get(ApiConfig.uri('get_employees_kuota.php'), headers: headers)
          .timeout(ApiConfig.requestTimeout);
      if (response.statusCode != 200) return null;
      final dynamic decoded = jsonDecode(response.body);
      dynamic raw = decoded;
      if (decoded is Map<String, dynamic>) {
        raw = decoded['data'] ?? decoded['employees'] ?? decoded['result'];
      }
      if (raw is! List) return null;
      for (final dynamic entry in raw) {
        if (entry is! Map<String, dynamic>) continue;
        final int? id = MyLeaveQuota._int(
          entry['employee_id'] ?? entry['id'] ?? entry['employeeId'],
        );
        if (id != employeeId) continue;
        return MyLeaveQuota.tryParse(entry, fallbackEmployeeId: employeeId);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Map<String, dynamic>? _extractMap(dynamic decoded) {
    if (decoded is Map<String, dynamic>) {
      final dynamic data = decoded['data'] ?? decoded['result'];
      if (data is Map<String, dynamic>) {
        return <String, dynamic>{...decoded, ...data};
      }
      if (data is List && data.isNotEmpty && data.first is Map<String, dynamic>) {
        return data.first as Map<String, dynamic>;
      }
      return decoded;
    }
    if (decoded is List && decoded.isNotEmpty && decoded.first is Map<String, dynamic>) {
      return decoded.first as Map<String, dynamic>;
    }
    return null;
  }

  static Future<List<Map<String, dynamic>>> fetchEmployees({
    http.Client? client,
  }) async {
    final http.Client httpClient = client ?? http.Client();
    lastError = null;
    try {
      final String? token = await AppSession.resolveToken();
      final http.Response response = await httpClient
          .get(
            ApiConfig.uri('employees.php'),
            headers: ApiConfig.authHeaders(token),
          )
          .timeout(const Duration(seconds: 20));
      if (response.statusCode != 200) {
        lastError = 'Gagal memuat daftar karyawan (HTTP ${response.statusCode})';
        return const [];
      }
      final dynamic decoded = jsonDecode(response.body);
      dynamic raw = decoded;
      if (decoded is Map<String, dynamic>) raw = decoded['data'];
      if (raw is! List) return const [];
      return raw
          .whereType<Map<String, dynamic>>()
          .map(
            (Map<String, dynamic> item) => <String, dynamic>{
              'id': item['id'],
              'name': (item['name'] ?? '').toString(),
              'nik': (item['nik'] ?? '').toString(),
              'phone': (item['mobile_no'] ??
                      item['no_hp'] ??
                      item['phone'] ??
                      item['whatsapp'] ??
                      '')
                  .toString(),
            },
          )
          .toList();
    } catch (e) {
      lastError = 'Gagal terhubung ke server: $e';
      return const [];
    }
  }

  static Future<LeaveBalanceResult?> addEntitlement({
    required int employeeId,
    required double days,
    required int year,
    http.Client? client,
  }) async {
    final http.Client httpClient = client ?? http.Client();
    lastError = null;
    try {
      final String? token = await AppSession.resolveToken();
      final http.Response response = await httpClient
          .post(
            ApiConfig.uri('tambah_kuota_cuti.php'),
            headers: ApiConfig.authHeaders(token),
            body: jsonEncode(<String, dynamic>{
              'employee_id': employeeId,
              'days': days,
              'entitlement_year': year,
            }),
          )
          .timeout(const Duration(seconds: 20));
      final dynamic decoded = jsonDecode(response.body);
      final Map<String, dynamic>? body = decoded is Map<String, dynamic>
          ? decoded
          : null;
      if (response.statusCode != 200 && response.statusCode != 201) {
        lastError = body == null
            ? 'Server balas HTTP ${response.statusCode}'
            : body['message']?.toString();
        return null;
      }
      if (body == null || body['success'] == false) {
        lastError = body == null
            ? 'Balasan server tidak valid'
            : body['message']?.toString();
        return null;
      }
      final dynamic data = body['data'];
      if (data is! Map<String, dynamic>) return null;
      return LeaveBalanceResult.fromJson(data);
    } catch (e) {
      lastError = 'Gagal terhubung ke server: $e';
      return null;
    }
  }
}
