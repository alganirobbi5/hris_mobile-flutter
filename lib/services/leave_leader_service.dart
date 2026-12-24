import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import 'app_session.dart';

class LeaveLeader {
  const LeaveLeader({
    required this.id,
    required this.userId,
    required this.employeeId,
    required this.username,
    required this.namaLengkap,
    required this.keterangan,
    this.jabatan = '',
    this.isHeadDivisi,
  });

  final int id;
  final int userId;
  final int? employeeId;
  final String username;
  final String namaLengkap;
  final String keterangan;
  final String jabatan;

  /// Penanda Head/Atasan Divisi dari server; null bila server belum mengirimkannya.
  final bool? isHeadDivisi;

  String get nama => namaLengkap.isNotEmpty
      ? namaLengkap
      : (username.isNotEmpty ? username : '-');

  String get displayName {
    final String name = nama;
    final String detail = _cleanJabatan(jabatan);
    if (detail.isEmpty || detail.toLowerCase() == name.toLowerCase()) return name;
    return '$name — $detail';
  }

  factory LeaveLeader.fromJson(Map<String, dynamic> json) {
    final int? userId =
        _int(json['user_id'] ?? json['leader_user_id'] ?? json['slt_id'] ?? json['leader_id']);
    final int? employeeId = _int(json['employee_id'] ?? json['id']);
    final int resolvedUserId = userId ?? employeeId ?? 0;
    final String rawJabatan = _text(
      json['jabatan'] ?? json['position'] ?? json['posisi'],
    );
    final String roleLabel = _text(
      json['role_label'] ?? json['role'] ?? json['user_role'],
    );
    final String rawKeterangan = _text(
      json['keterangan'] ?? json['divisi'] ?? json['division'],
    );
    final String jabatan = _resolveJabatan(rawJabatan, roleLabel, rawKeterangan);
    return LeaveLeader(
      id: _int(json['id']) ?? resolvedUserId,
      userId: resolvedUserId,
      employeeId: employeeId,
      username: _text(json['username'] ?? json['user_name']),
      namaLengkap: _text(
        json['nama_lengkap'] ?? json['full_name'] ?? json['name'] ?? json['nama'],
      ),
      keterangan: jabatan.isNotEmpty ? jabatan : rawKeterangan,
      jabatan: jabatan,
      isHeadDivisi: _bool(json['is_head_divisi']),
    );
  }

  static bool? _bool(dynamic value) {
    if (value is bool) return value;
    final String text = _text(value).toLowerCase();
    if (text == '1' || text == 'true') return true;
    if (text == '0' || text == 'false') return false;
    return null;
  }

  static String _resolveJabatan(
    String rawJabatan,
    String roleLabel, [
    String keterangan = '',
  ]) {
    final String jabatan = _cleanJabatan(rawJabatan);
    if (jabatan.isNotEmpty) return jabatan;
    final String role = _cleanJabatan(roleLabel);
    if (role.isNotEmpty) return role;
    return _cleanJabatan(keterangan);
  }

  static String _cleanJabatan(String value) {
    final String text = _text(value);
    final String normalized = text.toLowerCase();
    if (normalized == 'employee' ||
        normalized == 'employe' ||
        normalized == 'user') {
      return '';
    }
    return text;
  }

  static int? _int(dynamic value) {
    if (value is int) return value;
    return int.tryParse(value?.toString().trim() ?? '');
  }

  static String _text(dynamic value) {
    if (value == null) return '';
    final String text = value.toString().trim();
    return text.toLowerCase() == 'null' ? '' : text;
  }
}

class EligibleLeaveUser {
  const EligibleLeaveUser({
    required this.userId,
    required this.username,
    required this.namaLengkap,
    required this.employeeId,
    this.jabatan = '',
    this.divisionName = '',
  });

  final int userId;
  final String username;
  final String namaLengkap;
  final int? employeeId;
  final String jabatan;
  final String divisionName;

  String get displayName => namaLengkap.isNotEmpty ? namaLengkap : username;

  factory EligibleLeaveUser.fromJson(Map<String, dynamic> json) {
    return EligibleLeaveUser(
      userId:
          LeaveLeader._int(json['user_id']) ?? LeaveLeader._int(json['id']) ?? 0,
      username: LeaveLeader._text(json['username'] ?? json['user_name']),
      namaLengkap: LeaveLeader._text(json['nama_lengkap'] ?? json['full_name']),
      employeeId: LeaveLeader._int(json['employee_id']),
      divisionName: LeaveLeader._text(json['division_name']),
      jabatan: LeaveLeader._text(
        json['jabatan'] ?? json['designation_title'] ?? json['position'],
      ),
    );
  }
}

class LeaveLeadersResult {
  const LeaveLeadersResult({
    required this.leaders,
    required this.eligibleUsers,
  });

  final List<LeaveLeader> leaders;
  final List<EligibleLeaveUser> eligibleUsers;
}

class LeaveLeaderException implements Exception {
  const LeaveLeaderException(this.message);

  final String message;

  @override
  String toString() => message;
}

class LeaveLeaderService {
  const LeaveLeaderService._();

  static final ValueNotifier<int> revision = ValueNotifier<int>(0);

  static void notifyChanged() {
    revision.value = revision.value + 1;
  }

  /// Employee ID yang tercatat sebagai Ketua/Head/Atasan Divisi pada master divisi.
  static Future<Set<int>> fetchDivisionHeadEmployeeIds({
    http.Client? client,
  }) async {
    final bool ownsClient = client == null;
    final http.Client httpClient = client ?? http.Client();
    try {
      final String? token = await AppSession.resolveToken();
      final http.Response response = await httpClient
          .get(
            ApiConfig.uri('divisions.php'),
            headers: ApiConfig.authHeaders(token),
          )
          .timeout(ApiConfig.requestTimeout);
      if (response.statusCode != 200) return <int>{};
      final dynamic decoded = jsonDecode(response.body);
      dynamic raw = decoded;
      if (decoded is Map<String, dynamic>) {
        raw = decoded['data'] ?? decoded['divisions'] ?? decoded['result'];
      }
      if (raw is! List) return <int>{};
      final Set<int> ids = <int>{};
      for (final dynamic item in raw) {
        if (item is! Map) continue;
        final dynamic head =
            item['head_employee_id'] ?? item['ketua_employee_id'];
        final int? id =
            head is int ? head : int.tryParse(head?.toString().trim() ?? '');
        if (id != null && id > 0) ids.add(id);
      }
      return ids;
    } catch (_) {
      return <int>{};
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  /// Hanya pemberi persetujuan yang menjabat Head/Atasan Divisi. Penanda dari server
  /// diutamakan; [headEmployeeIds] dipakai bila server belum mengirimkannya.
  static List<LeaveLeader> hanyaHeadDivisi(
    List<LeaveLeader> leaders,
    Set<int> headEmployeeIds,
  ) {
    return leaders
        .where((LeaveLeader leader) =>
            leader.isHeadDivisi ??
            headEmployeeIds.contains(leader.employeeId))
        .toList();
  }

  /// Pilihan lama dipertahankan bila masih tersedia; bila hanya ada satu head,
  /// ia langsung terpilih.
  static int? pilihOtomatis(
    List<LeaveLeader> leaders,
    Set<int> headEmployeeIds,
    int? terpilih,
  ) {
    final List<LeaveLeader> kepala = hanyaHeadDivisi(leaders, headEmployeeIds);
    if (kepala.any((LeaveLeader l) => l.userId == terpilih)) return terpilih;
    return kepala.length == 1 ? kepala.single.userId : null;
  }

  static List<LeaveLeader> tanpaDiriSendiri(
    List<LeaveLeader> leaders,
    int? currentUserId,
  ) {
    if (currentUserId == null) return List<LeaveLeader>.of(leaders);
    return leaders
        .where((LeaveLeader leader) => leader.userId != currentUserId)
        .toList();
  }

  /// [milikSaya] hanya mengambil head divisi pengguna yang sedang login, untuk
  /// formulir pengajuan.
  static Future<LeaveLeadersResult> fetch({
    bool includeEligible = false,
    bool milikSaya = false,
    http.Client? client,
  }) async {
    final String? token = await AppSession.resolveToken();
    final Uri uri = ApiConfig.uri('leave_leaders.php').replace(
      queryParameters: <String, String>{
        if (includeEligible) 'eligible': '1',
        if (milikSaya) 'mine': '1',
      },
    );
    final bool ownsClient = client == null;
    final http.Client httpClient = client ?? http.Client();
    final http.Response response;
    try {
      response = await httpClient
          .get(uri, headers: ApiConfig.authHeaders(token))
          .timeout(ApiConfig.requestTimeout);
    } finally {
      if (ownsClient) httpClient.close();
    }
    final Map<String, dynamic> envelope = _decode(response.body);
    if (response.statusCode != 200) {
      throw LeaveLeaderException(_message(envelope, 'Gagal memuat daftar Head/Atasan Divisi.'));
    }
    if (envelope['success'] == false) {
      throw LeaveLeaderException(_message(envelope, 'Gagal memuat daftar Head/Atasan Divisi.'));
    }

    final List<dynamic> rawLeaders = _extractList(envelope, const <String>[
      'leaders',
      'data',
      'slt',
      'items',
      'result',
    ]);
    final Set<int> seenUserIds = <int>{};
    final List<LeaveLeader> leaders = <LeaveLeader>[];
    for (final dynamic item in rawLeaders) {
      if (item is! Map) continue;
      final LeaveLeader leader =
          LeaveLeader.fromJson(Map<String, dynamic>.from(item));
      if (leader.userId <= 0) continue;
      if (!seenUserIds.add(leader.userId)) continue;
      leaders.add(leader);
    }
    final List<dynamic> rawEligible =
        _extractList(envelope, const <String>['eligible_users', 'eligible']);
    final List<EligibleLeaveUser> eligible = rawEligible
        .whereType<Map>()
        .map((Map<dynamic, dynamic> e) =>
            EligibleLeaveUser.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    return LeaveLeadersResult(leaders: leaders, eligibleUsers: eligible);
  }

  static Future<void> add(
    int userId, {
    required String jabatan,
    http.Client? client,
  }) async {
    final String? token = await AppSession.resolveToken();
    final bool ownsClient = client == null;
    final http.Client httpClient = client ?? http.Client();
    final http.Response response;
    try {
      response = await httpClient
          .post(
            ApiConfig.uri('leave_leaders.php'),
            headers: ApiConfig.authHeaders(token),
            body: jsonEncode(<String, dynamic>{
              'user_id': userId,
              'jabatan': jabatan.trim(),
            }),
          )
          .timeout(ApiConfig.requestTimeout);
    } finally {
      if (ownsClient) httpClient.close();
    }
    final Map<String, dynamic> envelope = _decode(response.body);
    if (response.statusCode != 200 || envelope['success'] != true) {
      throw LeaveLeaderException(
        _message(envelope, 'Gagal menambahkan Head/Atasan Divisi.'),
      );
    }
    notifyChanged();
  }

  static Future<void> update(
    int leaderId, {
    required int userId,
    required String jabatan,
    http.Client? client,
  }) async {
    final String? token = await AppSession.resolveToken();
    final bool ownsClient = client == null;
    final http.Client httpClient = client ?? http.Client();
    final http.Response response;
    try {
      response = await httpClient
          .post(
            ApiConfig.uri('leave_leaders.php'),
            headers: ApiConfig.authHeaders(token),
            body: jsonEncode(<String, dynamic>{
              'action': 'update',
              'id': leaderId,
              'user_id': userId,
              'jabatan': jabatan.trim(),
            }),
          )
          .timeout(ApiConfig.requestTimeout);
    } finally {
      if (ownsClient) httpClient.close();
    }
    final Map<String, dynamic> envelope = _decode(response.body);
    if (response.statusCode != 200 || envelope['success'] != true) {
      throw LeaveLeaderException(
        _message(envelope, 'Gagal memperbarui data Head/Atasan Divisi.'),
      );
    }
    notifyChanged();
  }

  static Future<void> remove(int leaderId, {http.Client? client}) async {
    final String? token = await AppSession.resolveToken();
    final http.Request request = http.Request(
      'DELETE',
      ApiConfig.uri('leave_leaders.php'),
    );
    request.headers.addAll(ApiConfig.authHeaders(token));
    request.body = jsonEncode(<String, dynamic>{'action': 'delete', 'id': leaderId});
    final bool ownsClient = client == null;
    final http.Client httpClient = client ?? http.Client();
    final http.Response response;
    try {
      final http.StreamedResponse streamed = await httpClient
          .send(request)
          .timeout(ApiConfig.requestTimeout);
      response = await http.Response.fromStream(streamed);
    } finally {
      if (ownsClient) httpClient.close();
    }
    final Map<String, dynamic> envelope = _decode(response.body);
    if (response.statusCode != 200 || envelope['success'] != true) {
      throw LeaveLeaderException(
        _message(envelope, 'Gagal menghapus Head/Atasan Divisi.'),
      );
    }
    notifyChanged();
  }

  static List<dynamic> _extractList(
    Map<String, dynamic> envelope,
    List<String> keys,
  ) {
    // leave_leaders.php membungkus hasil di `data`, jadi cari di level atas
    // maupun di dalam objek `data` (mis. data.leaders, data.eligible_users).
    final List<Map<String, dynamic>> sources = <Map<String, dynamic>>[envelope];
    final dynamic decoded = envelope['data'];
    if (decoded is Map<String, dynamic>) sources.add(decoded);
    for (final Map<String, dynamic> source in sources) {
      for (final String key in keys) {
        final dynamic value = source[key];
        if (value is List) return value;
        if (value is Map<String, dynamic>) {
          for (final String nested in keys) {
            final dynamic nestedValue = value[nested];
            if (nestedValue is List) return nestedValue;
          }
          if (value['rows'] is List) return value['rows'] as List<dynamic>;
        }
      }
    }
    if (decoded is List) return decoded;
    return const <dynamic>[];
  }

  static Map<String, dynamic> _decode(String body) {
    try {
      final dynamic decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is List) {
        return <String, dynamic>{'data': decoded};
      }
      return <String, dynamic>{};
    } on FormatException {
      return <String, dynamic>{};
    }
  }

  static String _message(Map<String, dynamic> envelope, String fallback) {
    final dynamic message = envelope['message'];
    return message != null && message.toString().isNotEmpty
        ? message.toString()
        : fallback;
  }
}
