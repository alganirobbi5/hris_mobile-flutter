import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import 'app_session.dart';
import 'employee_request.dart';

class RiwayatCutiException implements Exception {
  const RiwayatCutiException(this.message);

  final String message;

  @override
  String toString() => message;
}

class RiwayatCutiItem {
  const RiwayatCutiItem({
    required this.id,
    required this.type,
    required this.leavFrom,
    required this.leavTo,
    required this.status,
    this.alasan = '',
    this.komentar = '',
    this.targetLeaderName = '',
    this.approvedByName = '',
    this.catatanLeader = '',
    this.createdAt = '',
    this.employeeName = '',
    this.category = '',
    this.department = '',
    this.startTime = '',
    this.endTime = '',
    this.employeeId,
    this.userId,
  });

  final int id;
  final String type;
  final String leavFrom;
  final String leavTo;
  final String status;
  final String alasan;
  final String komentar;
  final String targetLeaderName;
  final String approvedByName;
  final String catatanLeader;
  final String createdAt;
  final String employeeName;
  final String category;
  final String department;
  final String startTime;
  final String endTime;
  final int? employeeId;
  final int? userId;

  factory RiwayatCutiItem.fromJson(Map<String, dynamic> json) {
    final String firstName = _text(json['first_name'] ?? json['firstName'], '');
    final String lastName = _text(json['last_name'] ?? json['lastName'], '');
    final String namaLengkap = '$firstName $lastName'.trim();
    return RiwayatCutiItem(
      id: _int(json['id'] ?? json['leave_id']),
      type: _text(json['type'] ?? json['reason'] ?? json['keterangan'], '-'),
      leavFrom: _text(
        json['leav_from'] ?? json['leave_from'] ?? json['start_date'],
        '-',
      ),
      leavTo: _text(json['leav_to'] ?? json['leave_to'] ?? json['end_date'], '-'),
      status: _text(json['staus'] ?? json['status'], '-'),
      alasan: _text(json['alasan'] ?? json['reason'], ''),
      komentar: _text(json['komentar'] ?? json['comment'], ''),
      targetLeaderName: _text(json['target_leader_name'], ''),
      approvedByName: _text(json['approved_by_name'], ''),
      catatanLeader: _text(json['catatan_leader'], ''),
      createdAt: _text(
        json['created_at'] ?? json['tanggal_pengajuan'],
        '',
      ),
      employeeName: _text(
        json['employee_name'] ?? json['name'],
        namaLengkap,
      ),
      category: _text(
        json['category'] ??
            json['kategori'] ??
            json['jenis_cuti'] ??
            json['leave_category'],
        '',
      ),
      department: _text(
        json['department'] ??
            json['departemen'] ??
            json['division'] ??
            json['divisi'] ??
            json['department_name'],
        '',
      ),
      startTime: _text(
        json['start_time'] ?? json['jam_mulai'] ?? json['time_from'],
        '',
      ),
      endTime: _text(
        json['end_time'] ?? json['jam_selesai'] ?? json['time_to'],
        '',
      ),
      employeeId: _intOrNull(
        json['employee_id'] ?? json['id_employee'] ?? json['id_pegawai'],
      ),
      userId: _intOrNull(json['user_id'] ?? json['id_user']),
    );
  }

  static String _text(dynamic value, String fallback) {
    if (value == null) return fallback;
    final String text = value.toString().trim();
    if (text.isEmpty || text.toLowerCase() == 'null') return fallback;
    return text;
  }

  static int _int(dynamic value) {
    if (value is int) return value;
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  static int? _intOrNull(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    final int? parsed = int.tryParse(value?.toString().trim() ?? '');
    return (parsed == null || parsed <= 0) ? null : parsed;
  }
}

class RiwayatCutiService {
  const RiwayatCutiService._();

  static Future<List<RiwayatCutiItem>> fetch({
    http.Client? client,
    String? scope,
  }) async {
    final String? token = await AppSession.resolveToken();
    final int? employeeId = await AppSession.currentEmployeeId();
    final String? role = await AppSession.resolveRole();
    final bool ownsClient = client == null;
    final http.Client httpClient = client ?? http.Client();
    final http.Response response;
    try {
      response = await httpClient
          .get(
            EmployeeRequest.leaveHistory(employeeId, role: role, scope: scope),
            headers: ApiConfig.authHeaders(token),
          )
          .timeout(ApiConfig.requestTimeout);
    } finally {
      if (ownsClient) httpClient.close();
    }

    if (response.statusCode != 200) {
      throw RiwayatCutiException(
        'Gagal memuat riwayat cuti (HTTP ${response.statusCode}).',
      );
    }
    return parse(response.body);
  }

  static List<RiwayatCutiItem> parse(String body) {
    if (body.trim().isEmpty) return const <RiwayatCutiItem>[];
    dynamic decoded;
    try {
      decoded = jsonDecode(body);
    } on FormatException {
      return const <RiwayatCutiItem>[];
    }
    dynamic raw = decoded;
    if (decoded is Map<String, dynamic>) {
      raw = decoded['data'] ??
          decoded['items'] ??
          decoded['riwayat'] ??
          decoded['result'] ??
          decoded['riwayat_cuti'];
    }
    if (raw is! List) return const <RiwayatCutiItem>[];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(RiwayatCutiItem.fromJson)
        .toList();
  }

  static Future<RiwayatCutiPage> fetchPaged({
    http.Client? client,
    int page = 1,
    int limit = 10,
    String? search,
    String? date,
    String? category,
    String? department,
  }) async {
    final bool ownsClient = client == null;
    final http.Client httpClient = client ?? http.Client();
    try {
      final String? token = await AppSession.resolveToken();
      final int? employeeId = await AppSession.currentEmployeeId();
      final String? role = await AppSession.resolveRole();
      final http.Response response = await httpClient
          .get(
            EmployeeRequest.leaveHistory(
              employeeId,
              role: role,
              scope: 'all',
              page: page,
              limit: limit,
              search: search,
              date: date,
              category: category,
              department: department,
            ),
            headers: ApiConfig.authHeaders(token),
          )
          .timeout(ApiConfig.requestTimeout);
      if (response.statusCode != 200) {
        throw RiwayatCutiException(
          'Gagal memuat riwayat cuti (HTTP ${response.statusCode}).',
        );
      }
      return parsePage(response.body, page: page, limit: limit);
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  static RiwayatCutiPage parsePage(
    String body, {
    required int page,
    required int limit,
  }) {
    final List<RiwayatCutiItem> items = parse(body);
    Map<String, dynamic>? envelope;
    if (body.trim().isNotEmpty) {
      try {
        final dynamic decoded = jsonDecode(body);
        if (decoded is Map<String, dynamic>) envelope = decoded;
      } on FormatException {
        envelope = null;
      }
    }

    final dynamic pagination =
        envelope?['pagination'] ?? envelope?['meta'] ?? envelope;
    int? totalPages;
    int? total;
    if (pagination is Map<String, dynamic>) {
      totalPages = _intOf(pagination['total_pages'] ??
          pagination['last_page'] ??
          pagination['pages']);
      total = _intOf(pagination['total'] ?? pagination['total_data']);
    }
    totalPages ??= total != null && limit > 0
        ? (total / limit).ceil()
        : (items.isEmpty ? 1 : ((page - 1) * limit + items.length + limit - 1) ~/ limit);
    if (totalPages < 1) totalPages = 1;

    return RiwayatCutiPage(
      items: items,
      page: page < 1 ? 1 : page,
      totalPages: totalPages,
      total: total ?? items.length,
    );
  }

  static int? _intOf(dynamic value) {
    if (value is int) return value;
    return int.tryParse(value?.toString() ?? '');
  }
}

class RiwayatCutiPage {
  const RiwayatCutiPage({
    required this.items,
    required this.page,
    required this.totalPages,
    required this.total,
  });

  final List<RiwayatCutiItem> items;
  final int page;
  final int totalPages;
  final int total;
}
