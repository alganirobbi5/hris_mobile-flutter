import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import 'app_session.dart';

class KuotaCutiLogItem {
  const KuotaCutiLogItem({
    required this.tanggal,
    required this.employeeName,
    required this.mode,
    required this.days,
    required this.sebelum,
    required this.sesudah,
    required this.reason,
    this.hrName = '',
  });

  final String tanggal;
  final String employeeName;
  final String mode;
  final String days;
  final String sebelum;
  final String sesudah;
  final String reason;
  final String hrName;

  bool get isTambah => mode == 'tambah';

  static String _text(dynamic value, String fallback) {
    if (value == null) return fallback;
    final String text = value.toString().trim();
    if (text.isEmpty || text.toLowerCase() == 'null') return fallback;
    return text;
  }

  static String _number(dynamic value) {
    if (value is num) {
      final String text = value.toString();
      if (text.endsWith('.0')) return text.substring(0, text.length - 2);
      return text;
    }
    return _text(value, '0');
  }

  factory KuotaCutiLogItem.fromJson(Map<String, dynamic> json) {
    final String firstName = _text(json['first_name'] ?? json['firstName'], '');
    final String lastName = _text(json['last_name'] ?? json['lastName'], '');
    final String namaLengkap = '$firstName $lastName'.trim();
    final String rawMode = _text(
      json['mode'] ?? json['jenis'] ?? json['tipe'] ?? json['action'],
      'tambah',
    ).toLowerCase();

    return KuotaCutiLogItem(
      tanggal: _text(
        json['tanggal'] ?? json['created_at'] ?? json['date'] ?? json['waktu'],
        '-',
      ),
      employeeName: _text(
        json['employee_name'] ??
            json['nama_lengkap'] ??
            json['nama'] ??
            json['name'],
        namaLengkap,
      ),
      mode: rawMode == 'kurang' ||
              rawMode == 'subtract' ||
              rawMode == 'decrease' ||
              rawMode == 'minus'
          ? 'kurang'
          : 'tambah',
      days: _number(
        json['days'] ??
            json['jumlah_hari'] ??
            json['tambahan_hari'] ??
            json['days_changed'] ??
            json['jumlah'] ??
            0,
      ),
      sebelum: _number(
        json['sebelum'] ??
            json['before'] ??
            json['sisa_sebelum'] ??
            json['old_balance'] ??
            json['balance_before'] ??
            0,
      ),
      sesudah: _number(
        json['sesudah'] ??
            json['after'] ??
            json['sisa_sesudah'] ??
            json['new_balance'] ??
            json['balance_after'] ??
            0,
      ),
      reason: _text(json['reason'] ?? json['alasan'] ?? json['keterangan'], '-'),
      hrName: _text(
        json['nama_hr'] ??
            json['hr_name'] ??
            json['created_by_name'] ??
            json['created_by_full_name'] ??
            json['approved_by_name'] ??
            json['updated_by_name'] ??
            json['actor_name'] ??
            json['user_name'],
        '',
      ),
    );
  }
}

class KuotaCutiLogService {
  const KuotaCutiLogService._();

  static Future<List<KuotaCutiLogItem>> fetch({
    http.Client? client,
    int? employeeId,
  }) async {
    final bool ownsClient = client == null;
    final http.Client httpClient = client ?? http.Client();
    try {
      final String? token = await AppSession.resolveToken();
      final Map<String, String> params = <String, String>{};
      if (employeeId != null) {
        params['employee_id'] = employeeId.toString();
      }
      final Uri uri = ApiConfig.uri('log_kuota_cuti.php').replace(
        queryParameters: params.isEmpty ? null : params,
      );
      final http.Response response = await httpClient
          .get(uri, headers: ApiConfig.authHeaders(token))
          .timeout(ApiConfig.requestTimeout);
      if (response.statusCode != 200) return const <KuotaCutiLogItem>[];
      return parse(response.body);
    } catch (_) {
      return const <KuotaCutiLogItem>[];
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  static List<KuotaCutiLogItem> parse(String body) {
    if (body.trim().isEmpty) return const <KuotaCutiLogItem>[];
    final dynamic decoded = jsonDecode(body);
    dynamic raw = decoded;
    if (decoded is Map<String, dynamic>) {
      raw = decoded['data'] ??
          decoded['log'] ??
          decoded['logs'] ??
          decoded['riwayat'] ??
          decoded['result'];
    }
    if (raw is! List) return const <KuotaCutiLogItem>[];
    final List<KuotaCutiLogItem> items = raw
        .whereType<Map<String, dynamic>>()
        .map(KuotaCutiLogItem.fromJson)
        .toList();
    items.sort(
      (KuotaCutiLogItem a, KuotaCutiLogItem b) =>
          _urutan(b.tanggal).compareTo(_urutan(a.tanggal)),
    );
    return items;
  }

  static DateTime _urutan(String value) =>
      DateTime.tryParse(value.trim()) ??
      DateTime.fromMillisecondsSinceEpoch(0);
}
