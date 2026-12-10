import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import 'app_session.dart';
import 'cuti_kategori.dart';

class CompanyOptions {
  const CompanyOptions({
    required this.requestTypes,
    required this.leaveCategories,
    required this.izinKeluarCategories,
  });

  final List<String> requestTypes;
  final List<String> leaveCategories;
  final List<String> izinKeluarCategories;
}

class CompanyOptionService {
  const CompanyOptionService._();

  static const List<String> defaultRequestTypes = <String>[
    'Slip Gaji',
    'Surat Teguran',
    'Surat Peringatan',
    'Surat Keterangan Kerja',
    'Surat Keterangan Aktif Kerja',
    'Perubahan Data Pribadi',
    'BPJS & Asuransi',
    'Reimbursement / Klaim',
    'Lainnya',
  ];

  static final ValueNotifier<int> revision = ValueNotifier<int>(0);

  static const String endpoint = 'company_options.php';
  static const String requestTypesGroup = 'ticket_request_types';
  static const String leaveCategoriesGroup = 'leave_categories';
  static const String izinKeluarCategoriesGroup = 'izin_keluar_categories';

  static Future<CompanyOptions> fetch({http.Client? client}) async {
    final bool ownsClient = client == null;
    final http.Client httpClient = client ?? http.Client();
    try {
      final String? token = await AppSession.resolveToken();
      final Map<String, String> params = <String, String>{};
      final int? companyId = AppSession.getCompanyId();
      if (companyId != null) params['company_id'] = '$companyId';
      final http.Response response = await httpClient
          .get(
            ApiConfig.uri(endpoint).replace(
              queryParameters: params.isEmpty ? null : params,
            ),
            headers: ApiConfig.authHeaders(token),
          )
          .timeout(ApiConfig.requestTimeout);
      if (response.statusCode != 200) return _default();
      return parse(response.body);
    } catch (_) {
      return _default();
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  static CompanyOptions parse(String body) {
    final dynamic decoded = _decoded(body);
    if (decoded == null) return _default();
    Map<String, dynamic> source = decoded is Map<String, dynamic>
        ? decoded
        : <String, dynamic>{};
    for (final String key in <String>[
      'data',
      'options',
      'company_options',
      'result',
    ]) {
      final dynamic nested = source[key];
      if (nested is Map<String, dynamic>) {
        source = nested;
        break;
      }
    }
    return CompanyOptions(
      requestTypes: _group(
        source,
        const <String>[
          requestTypesGroup,
          'request_types',
          'ticket_types',
          'tipe_request',
        ],
        defaultRequestTypes,
      ),
      leaveCategories: _group(
        source,
        const <String>[
          leaveCategoriesGroup,
          'cuti_categories',
          'leave_types',
          'kategori_cuti',
        ],
        CutiKategori.daftar,
      ),
      izinKeluarCategories: _group(
        source,
        const <String>[
          izinKeluarCategoriesGroup,
          'izin_categories',
          'izin_types',
          'kategori_izin_keluar',
        ],
        IzinKeluarKategori.daftar,
      ),
    );
  }

  static Future<void> add({
    required String group,
    required String value,
    http.Client? client,
  }) =>
      _mutate(
        action: 'add',
        group: group,
        value: value,
        client: client,
      );

  static Future<void> delete({
    required String group,
    required String value,
    http.Client? client,
  }) =>
      _mutate(
        action: 'delete',
        group: group,
        value: value,
        client: client,
      );

  static Future<void> _mutate({
    required String action,
    required String group,
    required String value,
    http.Client? client,
  }) async {
    final bool ownsClient = client == null;
    final http.Client httpClient = client ?? http.Client();
    try {
      final String? token = await AppSession.resolveToken();
      final Map<String, dynamic> body = <String, dynamic>{
        'action': action,
        'group': group,
        'option_group': group,
        'key': group,
        'type': group,
        'value': value,
        'name': value,
        'label': value,
        'option': group,
        'option_name': group,
        'item': value,
      };
      final int? companyId = AppSession.getCompanyId();
      if (companyId != null) body['company_id'] = companyId;
      final http.Response response = await httpClient
          .post(
            ApiConfig.uri(endpoint),
            headers: ApiConfig.authHeaders(token),
            body: jsonEncode(body),
          )
          .timeout(ApiConfig.requestTimeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw const CompanyOptionException(
          'Gagal menyimpan opsi perusahaan.',
        );
      }
      final dynamic decoded = _decoded(response.body);
      if (decoded is Map<String, dynamic> && decoded['success'] == false) {
        throw CompanyOptionException(
          decoded['message']?.toString() ?? 'Gagal menyimpan opsi perusahaan.',
        );
      }
      revision.value++;
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  static CompanyOptions _default() => CompanyOptions(
        requestTypes: defaultRequestTypes,
        leaveCategories: CutiKategori.daftar,
        izinKeluarCategories: IzinKeluarKategori.daftar,
      );

  static List<String> _group(
    Map<String, dynamic> source,
    List<String> keys,
    List<String> fallback,
  ) {
    for (final String key in keys) {
      final dynamic raw = source[key];
      if (raw == null) continue;
      final List<String> hasil = _list(raw);
      if (hasil.isNotEmpty) return hasil;
    }
    return List<String>.from(fallback);
  }

  static List<String> _list(dynamic raw) {
    if (raw is String) {
      return raw
          .split(RegExp(r'[,;\n]'))
          .map((String value) => value.trim())
          .where((String value) => value.isNotEmpty)
          .toList();
    }
    if (raw is! List) return const <String>[];
    final List<String> hasil = <String>[];
    for (final dynamic item in raw) {
      if (item is String) {
        if (item.trim().isNotEmpty) hasil.add(item.trim());
      } else if (item is Map<String, dynamic>) {
        for (final String key in <String>[
          'name',
          'value',
          'label',
          'nama',
          'kategori',
          'tipe',
          'type',
        ]) {
          final dynamic value = item[key];
          if (value != null && value.toString().trim().isNotEmpty) {
            hasil.add(value.toString().trim());
            break;
          }
        }
      }
    }
    return hasil;
  }

  static dynamic _decoded(String body) {
    if (body.trim().isEmpty) return null;
    try {
      return jsonDecode(body);
    } on FormatException {
      return null;
    }
  }
}

class CompanyOptionException implements Exception {
  const CompanyOptionException(this.message);

  final String message;

  @override
  String toString() => message;
}
