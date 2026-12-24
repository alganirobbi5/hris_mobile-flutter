import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../config/api_config.dart';
import 'app_session.dart';

class EmployeeIdMissingException implements Exception {
  const EmployeeIdMissingException();

  @override
  String toString() => 'employee_id tidak ditemukan. Silakan login ulang.';
}

/// Request builders matching the deployed HRIS PHP endpoints.
///
/// login.php returns employee_id inside `data` (older backend) or inside
/// `data.user` (token backend). Both are normalized by AppSession before any
/// of these builders are used. `/profil.php` and `/riwayat_cuti.php` require
/// the employee_id query parameter; `/absen.php` and `/absen_pulang.php`
/// require it in the JSON body.
class EmployeeRequest {
  const EmployeeRequest._();

  /// Pesan fallback jika identitas sesi benar-benar tidak tersedia.
  static String absenUnavailableMessage(String? role) {
    return 'Sesi akun tidak lengkap. Silakan login ulang.';
  }

  static Uri profile(int? employeeId) =>
      _withEmployeeQuery('profil.php', employeeId);

  /// Profil akun yang sedang login tanpa employee_id (mis. Admin HR).
  static Uri profileSelf() => ApiConfig.uri('profil.php');

  /// Simpan email profil. Backend menentukan tabel tujuan dari sesi:
  /// karyawan -> employees.email, HR tanpa employee -> users.email.
  static Uri profileUpdate() => ApiConfig.uri('update_email.php');

  /// Endpoint lama yang juga menerima POST email bila endpoint baru belum
  /// terpasang di server.
  static Uri profileUpdateFallback() => ApiConfig.uri('profil.php');

  static Map<String, dynamic> profileUpdateBody(String email) =>
      <String, dynamic>{'email': email.trim()};

  /// Simpan nomor HP/WhatsApp profil. Endpoint baru memetakan nomor ke
  /// employees.mobile_no; endpoint lama menerima POST ke profil.php.
  static Uri profilePhoneUpdate() => ApiConfig.uri('update_no_hp.php');

  static Map<String, dynamic> profilePhoneUpdateBody(String phone) =>
      <String, dynamic>{'mobile_no': phone.trim(), 'no_hp': phone.trim()};

  /// Simpan username profil tanpa mengubah kata sandi.
  static Uri usernameUpdate() => ApiConfig.uri('update_username.php');

  static Map<String, dynamic> usernameUpdateBody(String username) =>
      <String, dynamic>{'username': username.trim()};

  static Uri credentialUpdate() =>
      ApiConfig.uri('update_username_password.php');

  static Uri credentialUpdateFallback() => ApiConfig.uri('update_account.php');

  static Map<String, dynamic> credentialUpdateFallbackBody({
    required String oldPassword,
    required String newPassword,
  }) =>
      <String, dynamic>{
        'current_password': oldPassword,
        'password': newPassword,
      };

  static Map<String, dynamic> credentialUpdateBody({
    required String oldPassword,
    required String newPassword,
    required String confirmPassword,
  }) =>
      <String, dynamic>{
        'old_password': oldPassword,
        'new_password': newPassword,
        'confirm_password': confirmPassword,
      };

  /// Riwayat cuti memakai satu endpoint untuk semua role.
  /// Backend `riwayat_cuti.php` sudah mengembalikan semua pengajuan untuk HR
  /// (employee_id null) dan hanya cuti sendiri untuk karyawan, dengan bentuk
  /// field yang sama — jadi tampilan tidak boleh bercabang.
  static Uri leaveHistory(
    int? employeeId, {
    String? role,
    String? scope,
    int? page,
    int? limit,
    String? search,
    String? date,
    String? category,
    String? department,
  }) {
    final Map<String, String> params = <String, String>{};
    final String? selectedScope = scope?.trim();
    if (selectedScope != null && selectedScope.isNotEmpty) {
      params['scope'] = selectedScope;
    }
    if (page != null) params['page'] = '$page';
    if (limit != null) params['limit'] = '$limit';
    final String? keyword = search?.trim();
    if (keyword != null && keyword.isNotEmpty) params['search'] = keyword;
    final String? tanggal = date?.trim();
    if (tanggal != null && tanggal.isNotEmpty) params['date'] = tanggal;
    final String? tipe = category?.trim();
    if (tipe != null && tipe.isNotEmpty && tipe != 'Semua Tipe') {
      params['category'] = tipe;
    }
    final String? departemen = department?.trim();
    if (departemen != null &&
        departemen.isNotEmpty &&
        departemen != 'Semua Departemen') {
      params['department'] = departemen;
    }
    return ApiConfig.uri('riwayat_cuti.php').replace(
      queryParameters: params.isEmpty ? null : params,
    );
  }

  static Uri leaveCreate() => ApiConfig.uri('cuti.php');

  /// `scope=leader` mengembalikan cuti yang ditujukan ke Leader bersangkutan;
  /// `scope=all` dipakai HR untuk memantau seluruh pengajuan.
  static Uri leaveReportUri({String? scope}) {
    final String? selected = scope?.trim();
    final Map<String, String> params = <String, String>{};
    if (selected != null && selected.isNotEmpty) {
      params['scope'] = selected;
    }
    return ApiConfig.uri('laporan_cuti.php').replace(queryParameters: params);
  }

  static Map<String, dynamic> leaveCreatePayload({
    required int? employeeId,
    required String title,
    required String reason,
    required String startDate,
    required String endDate,
    required int leaderUserId,
    int? replacementEmployeeId,
    num? days,
    String? category,
    String? startTime,
    String? endTime,
    String? employeeName,
    String? nik,
    String? department,
    String? position,
    String? suratDokter,
    bool allowMissingEmployee = false,
  }) {
    if (!allowMissingEmployee) _require(employeeId);
    return <String, dynamic>{
      'employee_id': ?employeeId,
      'title': title,
      'start_date': startDate,
      'end_date': endDate,
      'reason': reason,
      'leader_user_id': leaderUserId,
      'leader_id': leaderUserId,
      'slt_id': leaderUserId,
      'replacement_employee_id': ?replacementEmployeeId,
      'days': ?days,
      'category': ?category,
      'start_time': ?startTime,
      'end_time': ?endTime,
      'employee_name': ?employeeName,
      'nik': ?nik,
      'department': ?department,
      'position': ?position,
      'surat_dokter': ?suratDokter,
    };
  }

  static Map<String, dynamic> _absenBody({
    required double latitude,
    required double longitude,
    required String tanggalLokal,
    required String waktuLokal,
    double? accuracy,
    String? selfie,
  }) {
    return <String, dynamic>{
      'latitude': latitude.toString(),
      'longitude': longitude.toString(),
      if (accuracy != null && accuracy.isFinite && accuracy >= 0)
        'gps_accuracy': accuracy.toStringAsFixed(2),
      'tanggal_lokal': tanggalLokal,
      'waktu_lokal': waktuLokal,
      if (selfie != null && selfie.isNotEmpty) 'selfie': selfie,
    };
  }

  static Map<String, dynamic> absenMasuk({
    required int? employeeId,
    int? userId,
    required double latitude,
    required double longitude,
    required String tanggalLokal,
    required String waktuLokal,
    double? accuracy,
    String? selfie,
  }) {
    return <String, dynamic>{
      'employee_id': ?employeeId,
      'user_id': ?userId,
      ..._absenBody(
        latitude: latitude,
        longitude: longitude,
        tanggalLokal: tanggalLokal,
        waktuLokal: waktuLokal,
        accuracy: accuracy,
        selfie: selfie,
      ),
    };
  }

  static Map<String, dynamic> absenMasukAdmin({
    int? userId,
    int? employeeId,
    required double latitude,
    required double longitude,
    required String tanggalLokal,
    required String waktuLokal,
    double? accuracy,
    String? selfie,
  }) {
    return <String, dynamic>{
      'employee_id': ?employeeId,
      'user_id': ?userId,
      ..._absenBody(
        latitude: latitude,
        longitude: longitude,
        tanggalLokal: tanggalLokal,
        waktuLokal: waktuLokal,
        accuracy: accuracy,
        selfie: selfie,
      ),
    };
  }

  static Map<String, dynamic> absenPulang({
    required int? employeeId,
    int? userId,
    required double latitude,
    required double longitude,
    required String tanggalLokal,
    required String waktuLokal,
    double? accuracy,
    String? selfie,
  }) {
    return <String, dynamic>{
      'employee_id': ?employeeId,
      'user_id': ?userId,
      ..._absenBody(
        latitude: latitude,
        longitude: longitude,
        tanggalLokal: tanggalLokal,
        waktuLokal: waktuLokal,
        accuracy: accuracy,
        selfie: selfie,
      ),
    };
  }

  static Map<String, dynamic> absenPulangAdmin({
    int? userId,
    int? employeeId,
    required double latitude,
    required double longitude,
    required String tanggalLokal,
    required String waktuLokal,
    double? accuracy,
    String? selfie,
  }) {
    return <String, dynamic>{
      'employee_id': ?employeeId,
      'user_id': ?userId,
      ..._absenBody(
        latitude: latitude,
        longitude: longitude,
        tanggalLokal: tanggalLokal,
        waktuLokal: waktuLokal,
        accuracy: accuracy,
        selfie: selfie,
      ),
    };
  }

  static Uri selfieUri() => ApiConfig.uri('selfie.php');

  static Map<String, dynamic> absenKedua({
    required int? employeeId,
    int? userId,
    required double latitude,
    required double longitude,
    required String tanggalLokal,
    required String waktuLokal,
    double? accuracy,
    String? selfie,
  }) {
    return <String, dynamic>{
      'employee_id': ?employeeId,
      'user_id': ?userId,
      'type': 'second_clock_in',
      'action': 'second_clock_in',
      ..._absenBody(
        latitude: latitude,
        longitude: longitude,
        tanggalLokal: tanggalLokal,
        waktuLokal: waktuLokal,
        accuracy: accuracy,
        selfie: selfie,
      ),
    };
  }

  static Map<String, dynamic> absenKeduaAdmin({
    int? userId,
    int? employeeId,
    required double latitude,
    required double longitude,
    required String tanggalLokal,
    required String waktuLokal,
    double? accuracy,
    String? selfie,
  }) {
    return <String, dynamic>{
      'employee_id': ?employeeId,
      'user_id': ?userId,
      'type': 'second_clock_in',
      'action': 'second_clock_in',
      ..._absenBody(
        latitude: latitude,
        longitude: longitude,
        tanggalLokal: tanggalLokal,
        waktuLokal: waktuLokal,
        accuracy: accuracy,
        selfie: selfie,
      ),
    };
  }

  static Uri izinKeluarUri({
    bool allScope = false,
    String? status,
    String? scope,
    int? bulan,
    int? tahun,
  }) {
    final Map<String, String> params = <String, String>{};
    final String? selected = scope?.trim();
    if (selected != null && selected.isNotEmpty) {
      params['scope'] = selected;
    } else if (allScope) {
      params['scope'] = 'all';
    }
    if (bulan != null) params['bulan'] = '$bulan';
    if (tahun != null) params['tahun'] = '$tahun';
    final String? filter = status?.trim();
    if (filter != null && filter.isNotEmpty && filter != 'all') {
      params['status'] = filter;
    }
    return ApiConfig.uri('izin_keluar.php').replace(queryParameters: params);
  }

  static Map<String, dynamic> ajukanIzinKeluarBody({
    required String tanggal,
    required String jamKeluar,
    String? jamKembali,
    required bool kembaliKeKantor,
    required String kategori,
    required String alasan,
    required int leaderUserId,
  }) {
    return <String, dynamic>{
      'tanggal': tanggal,
      'jam_keluar': jamKeluar,
      'jam_kembali': jamKembali ?? '',
      'kembali_ke_kantor': kembaliKeKantor ? 1 : 0,
      'kategori': kategori,
      'alasan': alasan,
      'leader_user_id': leaderUserId,
      'leader_id': leaderUserId,
      'slt_id': leaderUserId,
    };
  }

  static Map<String, dynamic> approveIzinKeluarBody(
    int id,
    String status, {
    String? catatanHr,
  }) {
    return <String, dynamic>{
      'id': id,
      'status': status,
      if (catatanHr != null && catatanHr.trim().isNotEmpty)
        'catatan_hr': catatanHr.trim(),
    };
  }

  static Uri _withEmployeeQuery(String path, int? employeeId) {
    _require(employeeId);
    return ApiConfig.uri(path).replace(
      queryParameters: <String, String>{'employee_id': employeeId.toString()},
    );
  }

  static void _require(int? employeeId) {
    if (employeeId == null) throw const EmployeeIdMissingException();
  }

  // ──────────────────────────────────────────────────────────────────────
  // Pay Slip API
  // ──────────────────────────────────────────────────────────────────────
  /// GET daftar slip gaji. Tanpa employeeId (mis. HR) berarti semua karyawan.
  static Uri paySlipsUri({
    int? employeeId,
    int? tahun,
    int? bulan,
    String? kategori,
  }) {
    final Map<String, String> params = <String, String>{};
    if (employeeId != null) params['employee_id'] = employeeId.toString();
    if (tahun != null) params['tahun'] = '$tahun';
    if (bulan != null) params['bulan'] = '$bulan';
    if (kategori != null && kategori.isNotEmpty) params['kategori'] = kategori;
    return ApiConfig.uri('pay_slips.php')
        .replace(queryParameters: params.isEmpty ? null : params);
  }

  static Map<String, dynamic> paySlipCreateBody({
    required int employeeId,
    required String judul,
    required String bulan,
    required String tahun,
    required String catatan,
  }) {
    return <String, dynamic>{
      'action': 'create',
      'employee_id': employeeId,
      'judul': judul,
      'bulan': bulan,
      'tahun': tahun,
      'catatan': catatan,
    };
  }

  static Map<String, dynamic> paySlipUpdateBody({
    required int id,
    required String judul,
    required String bulan,
    required String tahun,
    required String catatan,
  }) {
    return <String, dynamic>{
      'action': 'update',
      'id': id,
      'judul': judul,
      'bulan': bulan,
      'tahun': tahun,
      'catatan': catatan,
    };
  }

  static Map<String, dynamic> paySlipDeleteBody({
    required int id,
  }) {
    return <String, dynamic>{
      'action': 'delete',
      'id': id,
    };
  }

  // ──────────────────────────────────────────────────────────────────────
  // Performance Management API
  // ──────────────────────────────────────────────────────────────────────
  /// GET daftar pengajuan performance beserta `comments` dan `can_review`.
  /// `reviewScope=true` dipakai tab "Perlu Review Head/Atasan Divisi".
  static Uri performanceManagementUri({
    int? employeeId,
    String? status,
    String? periode,
    bool reviewScope = false,
  }) {
    final Map<String, String> params = <String, String>{};
    if (employeeId != null) params['employee_id'] = employeeId.toString();
    if (status != null && status.isNotEmpty) params['status'] = status;
    if (periode != null && periode.isNotEmpty) params['periode'] = periode;
    if (reviewScope) params['scope'] = 'review';
    return ApiConfig.uri('performance_management.php')
        .replace(queryParameters: params.isEmpty ? null : params);
  }

  static Map<String, dynamic> performanceCreateBody({
    required int employeeId,
    required int atasanTujuanId,
    required String periode,
    required String periodLabel,
    required String judul,
    required String deskripsi,
    required String attachmentName,
  }) {
    final String p = periode.trim();
    final String pl = periodLabel.trim().isEmpty ? p : periodLabel.trim();
    return <String, dynamic>{
      'action': 'create',
      'employee_id': employeeId,
      'atasan_tujuan_id': atasanTujuanId,
      'periode': p,
      'period': p,
      'period_label': pl,
      'judul': judul,
      'deskripsi': deskripsi,
      'attachment_name': attachmentName,
    };
  }

  static Map<String, dynamic> performanceResubmitBody({
    required int id,
    required String attachmentName,
  }) {
    return <String, dynamic>{
      'action': 'resubmit',
      'id': id,
      'attachment_name': attachmentName,
    };
  }

  /// Ubah status oleh Head/Atasan Divisi. [status] salah satu dari 10 status resmi:
  /// submitted, on_reviewed, feedback, need_revise, revised, need_action,
  /// approved, rejected, completed, not_completed.
  static Map<String, dynamic> performanceReviewBody({
    required int id,
    required String status,
    required String reviewerNotes,
  }) {
    return <String, dynamic>{
      'action': 'review',
      'id': id,
      'status': status,
      'reviewer_notes': reviewerNotes,
    };
  }

  static Map<String, dynamic> performanceCommentBody({
    required int id,
    required String komentar,
  }) {
    return <String, dynamic>{
      'action': 'comment',
      'id': id,
      'komentar': komentar,
    };
  }

  static Map<String, dynamic> updateSltApproverBody({
    required int id,
    required int userId,
    int? employeeId,
    required String jabatan,
  }) {
    return <String, dynamic>{
      'action': 'update',
      'id': id,
      'user_id': userId,
      'employee_id': ?employeeId,
      'jabatan': jabatan.trim(),
    };
  }

  static Future<void> updateSltApprover({
    required int id,
    required int userId,
    int? employeeId,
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
            body: jsonEncode(updateSltApproverBody(
              id: id,
              userId: userId,
              employeeId: employeeId,
              jabatan: jabatan,
            )),
          )
          .timeout(ApiConfig.requestTimeout);
    } finally {
      if (ownsClient) httpClient.close();
    }
    final dynamic decoded = jsonDecode(response.body);
    final Map<String, dynamic> envelope =
        decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
    if (response.statusCode < 200 ||
        response.statusCode >= 300 ||
        envelope['success'] == false) {
      throw Exception(responseMessage(envelope, 'Gagal memperbarui data Head/Atasan Divisi.'));
    }
  }

  // ──────────────────────────────────────────────────────────────────────
  // HR Tickets / Pengajuan Administrasi API
  // ──────────────────────────────────────────────────────────────────────
  /// GET daftar tiket administrasi. Tanpa allScope hanya tiket milik sendiri.
  static Uri hrTicketsUri({bool allScope = false}) {
    final Map<String, String> params = <String, String>{};
    if (allScope) params['scope'] = 'all';
    return ApiConfig.uri('hr_tickets.php')
        .replace(queryParameters: params.isEmpty ? null : params);
  }

  /// POST multipart pengajuan administrasi karyawan/Head/Atasan Divisi.
  static Map<String, String> hrTicketCreateFields({
    required String adminType,
    required String title,
    required String description,
    String? neededDate,
  }) {
    return <String, String>{
      'action': 'create',
      'admin_type': adminType.trim(),
      'title': title.trim(),
      'description': description.trim(),
      if (neededDate != null && neededDate.trim().isNotEmpty)
        'needed_date': neededDate.trim(),
    };
  }

  /// POST multipart balasan HR (status approved/rejected + catatan + file).
  static Map<String, String> hrTicketReplyFields({
    required int id,
    required String status,
    required String hrReplyNote,
  }) {
    return <String, String>{
      'action': 'respond',
      'id': '$id',
      'ticket_id': '$id',
      'status': status,
      'hr_reply_note': hrReplyNote.trim(),
    };
  }

  static const String hrTicketCreateFileField = 'attachment';
  static const String hrTicketReplyFileField = 'reply_file';

  static bool multipartSucceeded(int statusCode, dynamic decoded) {
    if (statusCode < 200 || statusCode >= 300) return false;
    if (decoded is! Map<String, dynamic>) return true;
    if (decoded['success'] == false) return false;
    final dynamic statusRaw = decoded['status'];
    if (statusRaw == null) return true;
    if (statusRaw is bool) return statusRaw;
    if (statusRaw is num) return statusRaw == 1;
    final String status = statusRaw.toString().trim().toLowerCase();
    return status == 'true' ||
        status == '1' ||
        status == 'success' ||
        status == 'ok';
  }

  static String responseMessage(dynamic decoded, String fallback) {
    if (decoded is Map<String, dynamic>) {
      final String message =
          (decoded['message'] ?? decoded['error'] ?? '').toString().trim();
      if (message.isNotEmpty && message.toLowerCase() != 'null') return message;
    }
    return fallback;
  }

  static Future<Map<String, String>> authHeaders() async {
    await AppSession.ensureLoaded();
    final String? token = await AppSession.resolveToken();
    return ApiConfig.authHeaders(token);
  }

  static Future<Map<String, String>> authMultipartHeaders() async {
    await AppSession.ensureLoaded();
    final String? token = await AppSession.resolveToken();
    return ApiConfig.authHeadersMultipart(token);
  }

  static Future<http.Response> getWithAuth(
    Uri uri, {
    http.Client? client,
    Duration timeout = const Duration(seconds: 25),
  }) async {
    final bool ownsClient = client == null;
    final http.Client httpClient = client ?? http.Client();
    try {
      return await httpClient
          .get(uri, headers: await authHeaders())
          .timeout(timeout);
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  static Future<http.Response> postJsonWithAuth(
    Uri uri,
    Object body, {
    http.Client? client,
    Duration timeout = const Duration(seconds: 25),
  }) async {
    final bool ownsClient = client == null;
    final http.Client httpClient = client ?? http.Client();
    try {
      return await httpClient
          .post(uri, headers: await authHeaders(), body: jsonEncode(body))
          .timeout(timeout);
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  static Future<http.Response> sendMultipartWithAuth(
    http.MultipartRequest request, {
    http.Client? client,
    Duration timeout = const Duration(seconds: 25),
  }) async {
    request.headers.addAll(await authMultipartHeaders());
    final bool ownsClient = client == null;
    final http.Client httpClient = client ?? http.Client();
    try {
      final http.StreamedResponse streamed =
          await httpClient.send(request).timeout(timeout);
      return await http.Response.fromStream(streamed).timeout(timeout);
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  static String resolveServerFileUrl(String rawUrl) {
    final String raw = rawUrl.trim();
    if (raw.isEmpty) return '';
    final String normalized = raw.replaceAll('\\', '/');
    final String? managed = ApiConfig.managedRelativePath(normalized);
    if (managed != null && managed.startsWith('storage/')) {
      return ApiConfig.lampiranProxyUrl(managed);
    }
    final Uri? parsed = Uri.tryParse(normalized);
    if (parsed != null && parsed.hasScheme) {
      final String scheme = parsed.scheme.toLowerCase();
      if (scheme == 'http' || scheme == 'https') {
        return Uri.encodeFull(normalized);
      }
    }
    final int uploadsIdx = normalized.toLowerCase().indexOf('uploads/');
    final String relative = uploadsIdx >= 0
        ? normalized.substring(uploadsIdx)
        : normalized.replaceFirst(RegExp(r'^/+'), '');
    final String base = ApiConfig.baseUrl.endsWith('/')
        ? ApiConfig.baseUrl
        : '${ApiConfig.baseUrl}/';
    return Uri.encodeFull(Uri.parse(base).resolve(relative).toString());
  }

  static Future<void> attachPlatformFile(
    http.MultipartRequest request,
    PlatformFile file, {
    List<String> fieldNames = const <String>['file[]'],
  }) async {
    final String filename = file.name.trim().isEmpty
        ? 'lampiran_${DateTime.now().millisecondsSinceEpoch}'
        : file.name.trim();
    final List<int>? bytes = file.bytes;
    if (bytes != null) {
      for (final String field in fieldNames) {
        request.files.add(
          http.MultipartFile.fromBytes(
            field,
            bytes,
            filename: filename,
            contentType: _mediaTypeFromName(filename),
          ),
        );
      }
      return;
    }

    final String? safePath = kIsWeb ? null : file.path?.trim();
    if (!kIsWeb && safePath != null && safePath.isNotEmpty) {
      for (final String field in fieldNames) {
        request.files.add(
          await http.MultipartFile.fromPath(
            field,
            safePath,
            filename: filename,
            contentType: _mediaTypeFromName(filename),
          ),
        );
      }
      return;
    }

    throw Exception('Gagal membaca file lampiran: $filename');
  }

  static MediaType _mediaTypeFromName(String name) {
    final String ext = name.split('.').last.toLowerCase();
    const Map<String, String> map = <String, String>{
      'jpg': 'image/jpeg',
      'jpeg': 'image/jpeg',
      'png': 'image/png',
      'gif': 'image/gif',
      'webp': 'image/webp',
      'bmp': 'image/bmp',
      'heic': 'image/heic',
      'svg': 'image/svg+xml',
      'pdf': 'application/pdf',
      'doc': 'application/msword',
      'docx': 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
      'xls': 'application/vnd.ms-excel',
      'xlsx': 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      'ppt': 'application/vnd.ms-powerpoint',
      'pptx': 'application/vnd.openxmlformats-officedocument.presentationml.presentation',
      'csv': 'text/csv',
      'txt': 'text/plain',
      'rtf': 'application/rtf',
      'json': 'application/json',
      'xml': 'application/xml',
      'mp4': 'video/mp4',
      'm4v': 'video/x-m4v',
      'mov': 'video/quicktime',
      'webm': 'video/webm',
      'mkv': 'video/x-matroska',
      'avi': 'video/x-msvideo',
      '3gp': 'video/3gpp',
      'mpg': 'video/mpeg',
      'mpeg': 'video/mpeg',
      'ogg': 'video/ogg',
      'zip': 'application/zip',
      'rar': 'application/vnd.rar',
      '7z': 'application/x-7z-compressed',
    };
    final String mime = map[ext] ?? 'application/octet-stream';
    final List<String> parts = mime.split('/');
    if (parts.length != 2) return MediaType('application', 'octet-stream');
    return MediaType(parts[0], parts[1]);
  }
}
