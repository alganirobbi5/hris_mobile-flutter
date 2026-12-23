import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import 'app_session.dart';
import 'notif_badge_service.dart';

class NotifInboxItem {
  const NotifInboxItem({
    required this.id,
    required this.title,
    required this.message,
    required this.type,
    required this.createdAt,
    required this.sudahDibaca,
    required this.fitur,
  });

  final int id;
  final String title;
  final String message;
  final String type;
  final String createdAt;
  final bool sudahDibaca;
  final String fitur;

  NotifInboxItem copyWith({bool? sudahDibaca}) {
    return NotifInboxItem(
      id: id,
      title: title,
      message: message,
      type: type,
      createdAt: createdAt,
      sudahDibaca: sudahDibaca ?? this.sudahDibaca,
      fitur: fitur,
    );
  }

  factory NotifInboxItem.fromJson(Map<String, dynamic> json) {
    final String type = _text(json['type']);
    return NotifInboxItem(
      id: _int(json['id']),
      title: _text(json['title'], 'Notifikasi'),
      message: _text(json['message']),
      type: type,
      createdAt: _text(json['created_at'] ?? json['tanggal']),
      sudahDibaca:
          _text(json['read_at']).isNotEmpty || _bool(json['is_read']),
      fitur: NotifBadgeService.fiturDariTipe(type) ?? '',
    );
  }

  static int _int(dynamic value) {
    if (value is int) return value;
    return int.tryParse(value?.toString().trim() ?? '') ?? 0;
  }

  static bool _bool(dynamic value) {
    if (value is bool) return value;
    if (value is num) return value == 1;
    final String text = value?.toString().trim().toLowerCase() ?? '';
    return text == 'true' || text == '1';
  }

  static String _text(dynamic value, [String fallback = '']) {
    final String text = (value ?? '').toString().trim();
    if (text.isEmpty || text.toLowerCase() == 'null') return fallback;
    return text;
  }
}

class NotifInboxResult {
  const NotifInboxResult({required this.items, required this.unread});

  final List<NotifInboxItem> items;
  final int unread;
}

class NotifInboxService {
  const NotifInboxService._();

  static Future<NotifInboxResult> fetch({http.Client? client}) async {
    final bool ownsClient = client == null;
    final http.Client httpClient = client ?? http.Client();
    try {
      final String? token = await AppSession.resolveToken();
      final http.Response response = await httpClient
          .get(
            ApiConfig.uri('notifications.php').replace(
              queryParameters: <String, String>{'limit': '50'},
            ),
            headers: ApiConfig.authHeaders(token),
          )
          .timeout(ApiConfig.requestTimeout);
      final Map<String, dynamic> envelope = _decode(response.body);
      if (response.statusCode != 200 || envelope['success'] == false) {
        throw Exception(
          _message(envelope, 'Gagal memuat notifikasi.'),
        );
      }
      final dynamic raw = envelope['data'] ?? envelope['notifications'];
      final List<NotifInboxItem> items = raw is List
          ? raw
              .whereType<Map<String, dynamic>>()
              .map(NotifInboxItem.fromJson)
              .toList()
          : const <NotifInboxItem>[];
      final dynamic unreadRaw = envelope['unread'];
      final int unread = unreadRaw is num
          ? unreadRaw.toInt()
          : items.where((NotifInboxItem item) => !item.sudahDibaca).length;
      return NotifInboxResult(items: items, unread: unread);
    } on Exception {
      rethrow;
    } catch (_) {
      throw Exception('Gagal terhubung ke server.');
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  /// Menandai satu notifikasi (atau semua bila [id] null) sudah dibaca.
  static Future<int> markRead({int? id, http.Client? client}) async {
    final bool ownsClient = client == null;
    final http.Client httpClient = client ?? http.Client();
    try {
      final String? token = await AppSession.resolveToken();
      final http.Response response = await httpClient
          .post(
            ApiConfig.uri('notifications.php'),
            headers: ApiConfig.authHeaders(token),
            body: jsonEncode(<String, dynamic>{
              'action': 'mark_read',
              'id': ?id,
            }),
          )
          .timeout(ApiConfig.requestTimeout);
      final Map<String, dynamic> envelope = _decode(response.body);
      if (response.statusCode != 200) {
        throw Exception(_message(envelope, 'Gagal menandai notifikasi.'));
      }
      final dynamic unread = envelope['unread'];
      return unread is num ? unread.toInt() : 0;
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  static Map<String, dynamic> _decode(String body) {
    try {
      final dynamic decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
    return <String, dynamic>{};
  }

  static String _message(Map<String, dynamic> envelope, String fallback) {
    final String message = (envelope['message'] ?? '').toString().trim();
    return message.isEmpty ? fallback : message;
  }
}
