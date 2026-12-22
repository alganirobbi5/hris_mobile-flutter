import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/api_config.dart';
import '../models/lampiran_pengumuman.dart';
import 'app_session.dart';

class PengumumanItem {
  const PengumumanItem({
    required this.id,
    required this.judul,
    required this.isi,
    required this.tanggal,
    this.nomor,
    this.pembuat,
    this.pembuatRole,
    this.pembuatNama,
    this.lampiran,
    this.namaLampiran,
    this.lampiranList = const <LampiranPengumuman>[],
    this.targetPenerima,
    this.targetType,
    this.targetDivisionId,
    this.targetDivisionName,
    this.targetEmployeeIds = const <int>[],
    this.likesCount = 0,
    this.commentsCount = 0,
    this.likedByMe = false,
    this.allowComments = true,
  });

  final int? id;
  final String judul;
  final String isi;
  final String tanggal;
  final String? nomor;
  final String? pembuat;
  final String? pembuatRole;
  final String? pembuatNama;
  final String? lampiran;
  final String? namaLampiran;
  final List<LampiranPengumuman> lampiranList;
  final String? targetPenerima;
  final String? targetType;
  final int? targetDivisionId;
  final String? targetDivisionName;
  final List<int> targetEmployeeIds;
  final int likesCount;
  final int commentsCount;
  final bool likedByMe;
  final bool allowComments;

  String get targetLabel {
    final String type = (targetType ?? targetPenerima ?? 'all').toLowerCase();
    if (type == 'division' || type == 'divisi') {
      final String name = (targetDivisionName ?? '').trim();
      return name.isNotEmpty ? 'Divisi: $name' : 'Divisi Tertentu';
    }
    if (type == 'selected' || type == 'karyawan') return 'Karyawan Terpilih';
    return 'Semua Karyawan';
  }

  String? get pembuatTampil {
    final String? nama = pembuatNama?.trim();
    if (nama != null && nama.isNotEmpty) return nama;
    final String? fallback = pembuat?.trim();
    if (fallback == null || fallback.isEmpty) return null;
    final int slash = fallback.lastIndexOf('/');
    if (slash >= 0 && slash < fallback.length - 1) {
      return fallback.substring(slash + 1).trim();
    }
    return fallback;
  }

  String? get pembuatLabel {
    final String? nama = pembuatNama != null && pembuatNama!.isNotEmpty
        ? pembuatNama
        : pembuat;
    if (nama == null || nama.isEmpty) return null;
    final String role = pembuatRole?.trim() ?? '';
    return role.isEmpty ? nama : '$role/$nama';
  }

  static const int batasTampilUtama = 10;

  factory PengumumanItem.fromJson(Map<String, dynamic> json) {
    final dynamic idValue = json['id'] ?? json['pengumuman_id'];
    return PengumumanItem(
      id: idValue is int ? idValue : int.tryParse(idValue?.toString() ?? ''),
      judul: _textOf(
        json['judul'] ?? json['title'] ?? json['nama_pengumuman'],
        'Tanpa Judul',
      ),
      isi: _textOf(
        json['isi'] ??
            json['pesan'] ??
            json['content'] ??
            json['message'] ??
            json['deskripsi'],
        'Tidak ada isi pengumuman.',
      ),
      tanggal: _textOf(
        json['posted_at'] ??
            json['tanggal'] ??
            json['created_at'] ??
            json['date'] ??
            json['tanggal_post'],
        '-',
      ),
      nomor: _nomorDari(json, idValue),
      pembuat: _textOf(
        json['created_by'] ??
            json['insert_by'] ??
            json['pembuat'] ??
            json['dibuat_oleh'] ??
            json['created_by_name'],
        '',
      ).isEmpty
          ? null
          : _textOf(
              json['created_by'] ??
                  json['insert_by'] ??
                  json['pembuat'] ??
                  json['dibuat_oleh'] ??
                  json['created_by_name'],
              '',
            ),
      pembuatRole: _textOf(json['created_by_role'] ?? json['role_pembuat'], '')
          .isEmpty
          ? null
          : _textOf(json['created_by_role'] ?? json['role_pembuat'], ''),
      pembuatNama: _textOf(json['created_by_nama'] ?? json['nama_pembuat'], '')
          .isEmpty
          ? null
          : _textOf(json['created_by_nama'] ?? json['nama_pembuat'], ''),
      lampiran: _lampiranDari(json),
      namaLampiran: _textOf(
        json['nama_file'] ??
            json['nama_lampiran'] ??
            json['attachment_name'] ??
            json['file_name'] ??
            json['filename'],
        '',
      ).isEmpty
          ? null
          : _textOf(
              json['nama_file'] ??
                  json['nama_lampiran'] ??
                  json['attachment_name'] ??
                  json['file_name'] ??
                  json['filename'],
              '',
            ),
      lampiranList: LampiranPengumuman.listFromJsonValue(
        _lampiranDari(json),
        namaFileFallback: _textOf(
          json['nama_file'] ??
              json['nama_lampiran'] ??
              json['attachment_name'] ??
              json['file_name'] ??
              json['filename'],
          '',
        ).isEmpty
            ? null
            : _textOf(
                json['nama_file'] ??
                    json['nama_lampiran'] ??
                    json['attachment_name'] ??
                    json['file_name'] ??
                    json['filename'],
                '',
              ),
      ),
      targetPenerima: _textOf(
        json['target_penerima'] ?? json['target_mode'] ?? json['target'] ?? json['target_type'],
        '',
      ).isEmpty
          ? null
          : _textOf(
              json['target_penerima'] ?? json['target_mode'] ?? json['target'] ?? json['target_type'],
              '',
            ),
      targetType: _textOf(
        json['target_type'] ?? json['target_mode'] ?? json['target'],
        '',
      ).isEmpty
          ? null
          : _textOf(
              json['target_type'] ?? json['target_mode'] ?? json['target'],
              '',
            ),
      targetDivisionId: json['target_division_id'] is int
          ? json['target_division_id'] as int
          : int.tryParse((json['target_division_id'] ?? json['division_id'])?.toString() ?? ''),
      targetDivisionName: _textOf(
        json['target_division_name'] ?? json['division_name'] ?? json['divisi_name'] ?? json['divisi'],
        '',
      ).isEmpty
          ? null
          : _textOf(
              json['target_division_name'] ?? json['division_name'] ?? json['divisi_name'] ?? json['divisi'],
              '',
            ),
      targetEmployeeIds: _idListDari(json['target_employee_ids'] ?? json['recipient_employee_ids']),
      likesCount: _angkaDari(
        json['likes_count'] ?? json['jumlah_like'] ?? json['like_count'],
      ),
      commentsCount: _angkaDari(
        json['comments_count'] ??
            json['jumlah_komentar'] ??
            json['comment_count'],
      ),
      likedByMe: _boolDari(
        json['liked_by_me'] ?? json['is_liked'] ?? json['liked'],
      ),
      allowComments: (json.containsKey('allow_comments') ||
              json.containsKey('komentar_aktif'))
          ? _boolDari(json['allow_comments'] ?? json['komentar_aktif'])
          : true,
    );
  }

  static int _angkaDari(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString().trim() ?? '') ?? 0;
  }

  static bool _boolDari(dynamic value) {
    if (value is bool) return value;
    if (value is num) return value == 1;
    final String text = value?.toString().trim().toLowerCase() ?? '';
    return text == 'true' || text == '1' || text == 'ya';
  }

  static List<int> _idListDari(dynamic value) {
    dynamic raw = value;
    if (raw is String) {
      final String t = raw.trim();
      if (t.isEmpty) return const <int>[];
      try {
        raw = jsonDecode(t);
      } catch (_) {
        return const <int>[];
      }
    }
    if (raw is! List) return const <int>[];
    final List<int> ids = <int>[];
    for (final dynamic item in raw) {
      final int? id = item is int ? item : int.tryParse(item?.toString() ?? '');
      if (id != null && !ids.contains(id)) ids.add(id);
    }
    return ids;
  }

  static String? _nomorDari(Map<String, dynamic> json, dynamic idValue) {
    final String nomor = _textOf(
      json['announcement_number'] ??
          json['nomor_pengumuman'] ??
          json['no_pengumuman'] ??
          json['nomor'] ??
          json['no'],
      '',
    );
    if (nomor.isNotEmpty) return nomor;

    final int? id = idValue is int
        ? idValue
        : int.tryParse(idValue?.toString() ?? '');
    if (id == null) return null;
    return 'NO. ${id.toString().padLeft(3, '0')}/HRD';
  }

  static String? _lampiranDari(Map<String, dynamic> json) {
    final String value = _textOf(
      json['attachment'] ??
          json['attachments'] ??
          json['lampiran'] ??
          json['file'],
      '',
    );
    return value.isEmpty ? null : value;
  }

  static String _textOf(dynamic value, String fallback) {
    if (value == null) return fallback;
    final String text = value.toString().trim();
    return text.isEmpty ? fallback : text;
  }

  static DateTime? parseTanggal(String value) {
    final String trimmed = value.trim();
    if (trimmed.isEmpty || trimmed == '-') return null;

    return DateTime.tryParse(trimmed) ??
        (int.tryParse(trimmed) == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(
                _epochKeMilidetik(int.parse(trimmed)),
              ));
  }

  static String formatTanggal(String value) {
    final String trimmed = value.trim();
    if (trimmed.isEmpty || trimmed == '-') return '-';

    final DateTime? parsed = parseTanggal(trimmed);
    if (parsed == null) return trimmed;

    return DateFormat('d MMMM yyyy', 'id_ID').format(parsed);
  }

  static int _epochKeMilidetik(int value) {
    final bool inSeconds = value.abs() < 100000000000;
    return inSeconds ? value * 1000 : value;
  }
}

class PengumumanLikeResult {
  const PengumumanLikeResult({required this.liked, required this.likesCount});

  final bool liked;
  final int likesCount;
}

class PengumumanComment {
  const PengumumanComment({
    required this.id,
    required this.nama,
    required this.comment,
    required this.createdAt,
    this.userId = 0,
  });

  final int id;
  final String nama;
  final String comment;
  final String createdAt;
  final int userId;

  factory PengumumanComment.fromJson(Map<String, dynamic> json) {
    return PengumumanComment(
      id: PengumumanItem._angkaDari(json['id']),
      nama: PengumumanItem._textOf(
        json['nama'] ?? json['name'] ?? json['username'],
        'Karyawan',
      ),
      comment: PengumumanItem._textOf(json['comment'] ?? json['komentar'], ''),
      createdAt: PengumumanItem._textOf(
        json['created_at'] ?? json['tanggal'],
        '',
      ),
      userId: PengumumanItem._angkaDari(json['user_id'] ?? json['id_user']),
    );
  }
}

class PengumumanServiceException implements Exception {
  const PengumumanServiceException(this.message);

  final String message;

  @override
  String toString() => message;
}

class PengumumanService {
  PengumumanService._();

  static final ValueNotifier<int> perubahan = ValueNotifier<int>(0);

  static void notifyPerubahan() => perubahan.value++;

  static const Duration timeout = Duration(seconds: 30);

  static Future<String> cacheKey() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final int? companyId = prefs.getInt(AppSession.companyIdPrefKey) ??
        int.tryParse(prefs.getString(AppSession.companyIdPrefKey) ?? '');
    final int? userId = await AppSession.resolveUserId();
    final int? employeeId = await AppSession.currentEmployeeId();
    return 'pengumuman_cache_${companyId ?? 0}_${userId ?? employeeId ?? 0}';
  }

  static Future<List<PengumumanItem>?> readCache() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? raw = prefs.getString(await cacheKey());
      if (raw == null || raw.trim().isEmpty) return null;
      return parseItems(jsonDecode(raw));
    } catch (_) {
      return null;
    }
  }

  static Future<void> writeCache(String body) async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(await cacheKey(), body);
    } catch (_) {}
  }

  static List<PengumumanItem> parseItems(dynamic decoded) {
    dynamic rawData = decoded;
    if (decoded is Map<String, dynamic>) {
      rawData = decoded['data'] ??
          decoded['pengumuman'] ??
          decoded['result'] ??
          decoded['list'];
    }
    if (rawData is! List) return const <PengumumanItem>[];
    return rawData
        .whereType<Map<String, dynamic>>()
        .map(PengumumanItem.fromJson)
        .toList();
  }

  static Future<List<PengumumanItem>> fetch({
    http.Client? client,
  }) async {
    final http.Client httpClient = client ?? http.Client();
    try {
      final String? token = await AppSession.resolveToken();
      final Uri url = ApiConfig.uri('pengumuman.php');
      final http.Response response = await httpClient
          .get(url, headers: ApiConfig.authHeaders(token))
          .timeout(timeout);
      if (response.statusCode != 200) {
        throw PengumumanServiceException(
          'Gagal memuat pengumuman (HTTP ${response.statusCode}).',
        );
      }

      final dynamic decoded = jsonDecode(response.body);
      final List<PengumumanItem> items = parseItems(decoded);
      await writeCache(response.body);
      return items;
    } on PengumumanServiceException {
      rethrow;
    } on FormatException {
      throw const PengumumanServiceException(
        'Format data pengumuman tidak valid.',
      );
    } catch (_) {
      throw const PengumumanServiceException(
        'Gagal terhubung ke server. Periksa koneksi lalu coba lagi.',
      );
    }
  }

  static Future<PengumumanLikeResult> toggleLike(
    int noticeId, {
    http.Client? client,
  }) async {
    final Map<String, dynamic> body = await _post(
      <String, dynamic>{'action': 'toggle_like', 'id': noticeId},
      client,
    );
    final dynamic liked = body['liked'];
    return PengumumanLikeResult(
      liked: liked == true || liked == 1 || liked?.toString() == 'true',
      likesCount: _intDari(body['likes_count']),
    );
  }

  static Future<List<PengumumanComment>> comments(
    int noticeId, {
    http.Client? client,
  }) async {
    final bool ownsClient = client == null;
    final http.Client httpClient = client ?? http.Client();
    try {
      final String? token = await AppSession.resolveToken();
      final http.Response response = await httpClient
          .get(
            ApiConfig.uri('pengumuman.php').replace(
              queryParameters: <String, String>{
                'action': 'comments',
                'id': '$noticeId',
              },
            ),
            headers: ApiConfig.authHeaders(token),
          )
          .timeout(timeout);
      final Map<String, dynamic> body = _decodeMap(response.body);
      if (response.statusCode != 200 || body['success'] == false) {
        throw PengumumanServiceException(
          _pesanServer(body, 'Gagal memuat komentar.'),
        );
      }
      final dynamic raw = body['data'];
      return raw is List
          ? raw
              .whereType<Map<String, dynamic>>()
              .map(PengumumanComment.fromJson)
              .toList()
          : const <PengumumanComment>[];
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  static Future<PengumumanComment> addComment(
    int noticeId,
    String comment, {
    http.Client? client,
  }) async {
    final Map<String, dynamic> body = await _post(
      <String, dynamic>{
        'action': 'comment',
        'id': noticeId,
        'comment': comment.trim(),
      },
      client,
    );
    final dynamic raw = body['data'];
    if (raw is Map<String, dynamic>) {
      return PengumumanComment.fromJson(raw);
    }
    return PengumumanComment(
      id: 0,
      nama: '',
      comment: comment.trim(),
      createdAt: '',
    );
  }

  static Future<void> editComment(
    int commentId,
    String comment, {
    http.Client? client,
  }) async {
    await _post(<String, dynamic>{
      'action': 'edit_comment',
      'comment_id': commentId,
      'comment': comment.trim(),
    }, client);
  }

  static Future<int?> deleteComment(
    int commentId, {
    http.Client? client,
  }) async {
    final Map<String, dynamic> body = await _post(
      <String, dynamic>{
        'action': 'delete_comment',
        'comment_id': commentId,
      },
      client,
    );
    final dynamic count = body['comments_count'];
    return count == null ? null : _intDari(count);
  }

  static Future<Map<String, dynamic>> _post(
    Map<String, dynamic> body,
    http.Client? client,
  ) async {
    final bool ownsClient = client == null;
    final http.Client httpClient = client ?? http.Client();
    try {
      final String? token = await AppSession.resolveToken();
      final http.Response response = await httpClient
          .post(
            ApiConfig.uri('pengumuman.php'),
            headers: ApiConfig.authHeaders(token),
            body: jsonEncode(body),
          )
          .timeout(timeout);
      final Map<String, dynamic> decoded = _decodeMap(response.body);
      if (response.statusCode < 200 ||
          response.statusCode >= 300 ||
          decoded['success'] == false) {
        throw PengumumanServiceException(
          _pesanServer(
            decoded,
            'Gagal memproses pengumuman (HTTP ${response.statusCode}).',
          ),
        );
      }
      return decoded;
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  static Map<String, dynamic> _decodeMap(String body) {
    try {
      final dynamic decoded = jsonDecode(body);
      return decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
    } on FormatException {
      return <String, dynamic>{};
    }
  }

  static String _pesanServer(Map<String, dynamic> body, String fallback) {
    final String message =
        (body['message'] ?? body['error'] ?? '').toString().trim();
    return message.isEmpty ? fallback : message;
  }

  static int _intDari(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString().trim() ?? '') ?? 0;
  }
}
