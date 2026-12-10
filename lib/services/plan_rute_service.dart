import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import 'app_session.dart';

class PlanRuteItem {
  const PlanRuteItem({
    required this.id,
    required this.judul,
    required this.tanggal,
    required this.alamat,
    this.createdBy = '',
    this.userId = 0,
    this.employeeId,
    this.createdAt = '',
    this.latitude,
    this.longitude,
    this.deskripsi = '',
  });

  final int id;
  final String judul;
  final String tanggal;
  final String alamat;
  final String createdBy;
  final int userId;
  final int? employeeId;
  final String createdAt;
  final double? latitude;
  final double? longitude;
  final String deskripsi;

  DateTime? get tanggalDate => DateTime.tryParse(tanggal);

  bool get punyaKoordinat => latitude != null && longitude != null;

  factory PlanRuteItem.fromJson(Map<String, dynamic> json) {
    return PlanRuteItem(
      id: _int(json['id']),
      judul: _text(json['judul'] ?? json['title']),
      tanggal: _text(json['tanggal'] ?? json['date']),
      alamat: _text(json['alamat'] ?? json['address']),
      createdBy: _text(
        json['created_by'] ?? json['created_by_name'] ?? json['nama_pembuat'],
      ),
      userId: _int(json['user_id']),
      employeeId: json['employee_id'] == null
          ? null
          : _int(json['employee_id']),
      createdAt: _text(json['created_at']),
      latitude: _double(json['latitude'] ?? json['lat']),
      longitude: _double(json['longitude'] ?? json['lng']),
      deskripsi: _text(json['deskripsi'] ?? json['description']),
    );
  }
}

class PlanRuteResult {
  const PlanRuteResult({required this.items, required this.isHr});

  final List<PlanRuteItem> items;
  final bool isHr;
}

class PlanRuteException implements Exception {
  const PlanRuteException(this.message);

  final String message;

  @override
  String toString() => message;
}

class PlanRuteService {
  const PlanRuteService._();

  static const String endpoint = 'plan_rute.php';

  static Future<PlanRuteResult> fetch({http.Client? client}) async {
    final bool ownsClient = client == null;
    final http.Client httpClient = client ?? http.Client();
    try {
      final String? token = await AppSession.resolveToken();
      final http.Response response = await httpClient
          .get(
            ApiConfig.uri(endpoint),
            headers: ApiConfig.authHeaders(token),
          )
          .timeout(ApiConfig.requestTimeout);
      final Map<String, dynamic> body = _map(_decoded(response.body));
      if (response.statusCode < 200 ||
          response.statusCode >= 300 ||
          body['success'] == false) {
        throw PlanRuteException(
          _pesan(body, 'Gagal memuat Route Plan (HTTP ${response.statusCode}).'),
        );
      }
      final dynamic raw = body['data'];
      final List<PlanRuteItem> items = raw is List
          ? raw
              .whereType<Map<String, dynamic>>()
              .map(PlanRuteItem.fromJson)
              .toList()
          : <PlanRuteItem>[];
      return PlanRuteResult(
        items: items,
        isHr: _bool(body['is_hr']),
      );
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  static Future<void> simpan({
    int? id,
    required String judul,
    required String tanggal,
    required String alamat,
    String deskripsi = '',
    String? editReason,
    http.Client? client,
  }) {
    return _post(<String, dynamic>{
      'action': id == null ? 'create' : 'update',
      'id': ?id,
      'judul': judul.trim(),
      'tanggal': tanggal,
      'alamat': alamat.trim(),
      'deskripsi': deskripsi.trim(),
      'edit_reason': ?editReason,
    }, client);
  }

  static Future<void> hapus(int id, {http.Client? client}) {
    return _post(<String, dynamic>{'action': 'delete', 'id': id}, client);
  }

  static Future<void> _post(
    Map<String, dynamic> body,
    http.Client? client,
  ) async {
    final bool ownsClient = client == null;
    final http.Client httpClient = client ?? http.Client();
    try {
      final String? token = await AppSession.resolveToken();
      final http.Response response = await httpClient
          .post(
            ApiConfig.uri(endpoint),
            headers: ApiConfig.authHeaders(token),
            body: jsonEncode(body),
          )
          .timeout(ApiConfig.requestTimeout);
      final Map<String, dynamic> decoded = _map(_decoded(response.body));
      if (response.statusCode < 200 ||
          response.statusCode >= 300 ||
          decoded['success'] == false) {
        throw PlanRuteException(
          _pesan(decoded, 'Gagal menyimpan Route Plan.'),
        );
      }
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  static String _pesan(Map<String, dynamic> body, String fallback) {
    final String message = _text(body['message'] ?? body['error']);
    return message.isEmpty ? fallback : message;
  }

  static dynamic _decoded(String body) {
    if (body.trim().isEmpty) return null;
    try {
      return jsonDecode(body);
    } on FormatException {
      return null;
    }
  }

  static Map<String, dynamic> _map(dynamic value) =>
      value is Map<String, dynamic> ? value : <String, dynamic>{};

  static bool _bool(dynamic value) {
    if (value is bool) return value;
    if (value is num) return value == 1;
    final String text = value?.toString().trim().toLowerCase() ?? '';
    return text == 'true' || text == '1' || text == 'ok';
  }
}

int _int(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString().trim() ?? '') ?? 0;
}

String _text(dynamic value) {
  if (value == null) return '';
  final String text = value.toString().trim();
  return text.toLowerCase() == 'null' ? '' : text;
}

double? _double(dynamic value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString().trim());
}
