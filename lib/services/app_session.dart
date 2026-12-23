import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../config/api_config.dart';
import 'leave_leader_service.dart';
import 'notification_service.dart';

class AppSession {
  static const String userIdPrefKey = 'user_id';
  static const String isLeaveLeaderPrefKey = 'is_leave_leader';
  static const String companyIdPrefKey = 'company_id';
  static const String companyCodePrefKey = 'company_code';
  static const String companyNamePrefKey = 'company_name';
  static GlobalKey<NavigatorState>? navigatorKey;
  static bool _sedangRedirectLogin = false;

  static int? userId;
  static int? employeeId;
  static String? username;
  static String? name;
  static String? role;
  static String? token;
  static bool isLeaveLeader = false;
  static int? companyId;
  static String? companyCode;
  static String? companyName;

  /// Populate from the login JSON response.
  /// Deployed login.php (pre-token): { status, message, data: { user_id,
  /// employee_id, username, role, nama_lengkap } }.
  /// Token backend: { success, message, data: { token, user: { ... } } }.
  /// Both shapes are normalized here; employee_id is never derived from
  /// user_id because the two ids refer to different tables.
  static Future<void> setFromLogin(Map<String, dynamic> response) async {
    final Map<String, dynamic> data = _asMap(response['data']);
    final Map<String, dynamic> user = _asMap(data['user']);

    final List<Map<String, dynamic>> sources = _sessionSources(response);
    final Map<String, dynamic> company = _asMap(data['company']);
    final List<Map<String, dynamic>> identitySources =
        <Map<String, dynamic>>[user, company, ...sources];

    token = _text(data['token']) ?? extractToken(response);
    userId = _asInt(user['user_id']) ??
        _firstInt(identitySources, const <String>['user_id', 'id']);
    employeeId = _firstInt(identitySources, const <String>['employee_id']);
    username = _firstText(identitySources, const <String>['username']);
    name = _firstText(
      identitySources,
      const <String>['nama_lengkap', 'full_name', 'name'],
    );
    role = _text(user['role']) ??
        _firstText(identitySources, const <String>['role']);
    isLeaveLeader = _firstBool(
      identitySources,
      const <String>['is_leave_leader'],
    );
    companyId = _firstInt(
      identitySources,
      const <String>['company_id', 'companyId'],
    );
    companyCode = _firstText(
      identitySources,
      const <String>['company_code', 'companyCode', 'kode_perusahaan'],
    );
    companyName = _firstText(
      identitySources,
      const <String>['company_name', 'companyName', 'nama_perusahaan'],
    );

    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await _persist(prefs);
  }

  static Map<String, dynamic> _asMap(dynamic value) =>
      value is Map<String, dynamic> ? value : <String, dynamic>{};

  static List<Map<String, dynamic>> _sessionSources(
    Map<String, dynamic> response,
  ) {
    final List<Map<String, dynamic>> sources = <Map<String, dynamic>>[];

    void addIfMap(dynamic value) {
      if (value is Map<String, dynamic>) sources.add(value);
    }

    final dynamic data = response['data'];
    addIfMap(data);
    if (data is List && data.isNotEmpty && data.first is Map<String, dynamic>) {
      addIfMap(data.first);
    }
    if (data is Map<String, dynamic>) {
      addIfMap(data['data']);
      addIfMap(data['result']);
    }
    addIfMap(response);

    return sources;
  }

  static int? _firstInt(
    List<Map<String, dynamic>> sources,
    List<String> keys,
  ) {
    for (final Map<String, dynamic> source in sources) {
      for (final String key in keys) {
        final int? value = _asInt(source[key]);
        if (value != null) return value;
      }
    }
    return null;
  }

  static bool _firstBool(
    List<Map<String, dynamic>> sources,
    List<String> keys,
  ) {
    for (final Map<String, dynamic> source in sources) {
      for (final String key in keys) {
        final dynamic value = source[key];
        if (value is bool) return value;
        if (value is num) return value == 1;
        if (value is String) {
          final String text = value.trim().toLowerCase();
          if (text == 'true' || text == '1') return true;
          if (text == 'false' || text == '0') return false;
        }
      }
    }
    return false;
  }

  static bool? _optionalBool(dynamic value) {
    if (value is bool) return value;
    if (value is num) return value == 1;
    if (value is String) {
      final String text = value.trim().toLowerCase();
      if (text == 'true' || text == '1') return true;
      if (text == 'false' || text == '0') return false;
    }
    return null;
  }

  static String? _firstText(
    List<Map<String, dynamic>> sources,
    List<String> keys,
  ) {
    for (final Map<String, dynamic> source in sources) {
      for (final String key in keys) {
        final String? value = _text(source[key]);
        if (value != null) return value;
      }
    }
    return null;
  }

  /// Token dari respons login: `token`, `data.token`, `data.data.token`,
  /// atau `data.user.token`.
  static String? extractToken(Map<String, dynamic> response) {
    for (final Map<String, dynamic> source in _tokenSources(response)) {
      final String? value = _text(source['token'] ?? source['api_token']);
      if (value != null) return value;
    }
    return null;
  }

  /// True bila backend menggunakan mode token (field token ada di respons),
  /// termasuk ketika nilainya null/kosong — ini harus ditolak sebagai login gagal.
  static bool responseDeclaresToken(Map<String, dynamic> response) {
    for (final Map<String, dynamic> source in _tokenSources(response)) {
      if (source.containsKey('token') || source.containsKey('api_token')) {
        return true;
      }
    }
    return false;
  }

  static List<Map<String, dynamic>> _tokenSources(
      Map<String, dynamic> response) {
    final List<Map<String, dynamic>> sources = <Map<String, dynamic>>[
      response,
    ];
    final dynamic data = response['data'];
    if (data is Map<String, dynamic>) {
      sources.add(data);
      final dynamic nested = data['data'];
      if (nested is Map<String, dynamic>) sources.add(nested);
      final dynamic user = data['user'];
      if (user is Map<String, dynamic>) sources.add(user);
    }
    return sources;
  }

  /// Rehydrate the in-memory statics from disk. Must run on every cold start:
  /// main() routes to MainScreen from prefs, so the statics would otherwise stay null.
  static Future<void> restore([SharedPreferences? prefs]) async {
    final SharedPreferences store = prefs ?? await SharedPreferences.getInstance();
    userId = _readIntPref(store, userIdPrefKey);
    employeeId = _readIntPref(store, ApiConfig.employeeIdPrefKey);
    username = _text(store.getString('username'));
    name = _text(store.getString('nama_lengkap'));
    role = _text(store.getString('role'));
    isLeaveLeader = store.getBool(isLeaveLeaderPrefKey) ?? false;
    token = _text(store.getString(ApiConfig.authTokenPrefKey)) ??
        _text(store.getString(ApiConfig.tokenPrefKey));
    companyId = _readIntPref(store, companyIdPrefKey);
    companyCode = _text(store.getString(companyCodePrefKey));
    companyName = _text(store.getString(companyNamePrefKey));
  }

  /// Pastikan sesi penting terhidrasi dari SharedPreferences, terutama saat
  /// web di-refresh dan static in-memory masih kosong.
  static Future<void> ensureLoaded([SharedPreferences? prefs]) async {
    final bool perluMuat = userId == null ||
        employeeId == null ||
        token == null ||
        token!.trim().isEmpty ||
        role == null ||
        role!.trim().isEmpty ||
        companyId == null;
    if (!perluMuat) return;
    await restore(prefs);
  }

  /// Single source of truth for the Bearer token. Falls back to the same
  /// SharedPreferences key used by [setFromLogin] so a valid persisted session
  /// is never rejected just because the statics were not restored.
  static Future<String?> resolveToken() async {
    final String? current = _text(token);
    if (current != null) return current;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? stored = _text(prefs.getString(ApiConfig.authTokenPrefKey)) ??
        _text(prefs.getString(ApiConfig.tokenPrefKey));
    if (stored != null) token = stored;
    return stored;
  }

  static Future<bool> verifikasiSesiAwal({
    SharedPreferences? prefs,
    http.Client? client,
  }) async {
    final SharedPreferences store = prefs ?? await SharedPreferences.getInstance();
    await restore(store);

    final String? tokenAwal = _text(store.getString(ApiConfig.authTokenPrefKey)) ??
        _text(store.getString(ApiConfig.tokenPrefKey));
    if (tokenAwal == null || tokenAwal.isEmpty) {
      token = null;
      return false;
    }
    token = tokenAwal;

    final bool ownsClient = client == null;
    final http.Client httpClient = client ?? http.Client();
    try {
      final http.Response response = await httpClient
          .get(
            ApiConfig.uri('me.php'),
            headers: ApiConfig.authHeaders(tokenAwal),
          )
          .timeout(ApiConfig.requestTimeout);
      Map<String, dynamic> decoded = const <String, dynamic>{};
      try {
        decoded = _asMap(jsonDecode(response.body));
      } on FormatException {
        decoded = const <String, dynamic>{};
      }

      final String pesan = decoded['message']?.toString().toLowerCase() ?? '';
      final bool tokenDitolak = response.statusCode == 401 ||
          (decoded['success'] == false &&
              (pesan.contains('sesi login berakhir') ||
                  pesan.contains('token tidak valid') ||
                  pesan.contains('unauthorized')));
      if (tokenDitolak) {
        await handleSessionExpired(
          message: decoded['message']?.toString(),
          perangkatLain: decoded['code']?.toString() == 'SESSION_REPLACED',
        );
        return false;
      }
      return true;
    } catch (_) {
      return true;
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  static Future<int?> resolveUserId([SharedPreferences? prefs]) async {
    final int? current = userId;
    if (current != null) return current;
    final SharedPreferences store =
        prefs ?? await SharedPreferences.getInstance();
    final int? stored = _readIntPref(store, userIdPrefKey);
    if (stored != null) userId = stored;
    return stored;
  }

  /// Role from the same session keys used by setFromLogin/restore.
  static Future<String?> resolveRole() async {
    final String? current = _text(role);
    if (current != null) return current;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? stored = _text(prefs.getString('role'));
    if (stored != null) role = stored;
    return stored;
  }

  static Future<String?> resolveUsername() async {
    final String? current = _text(username);
    if (current != null) return current;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? stored = _text(prefs.getString('username'));
    if (stored != null) username = stored;
    return stored;
  }

  static Future<bool> resolveIsLeaveLeader() async {
    if (isLeaveLeader) return true;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    isLeaveLeader = prefs.getBool(isLeaveLeaderPrefKey) ?? false;
    return isLeaveLeader;
  }

  static Future<void> setLeaveLeader(bool value) async {
    if (isLeaveLeader == value) return;
    isLeaveLeader = value;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setBool(isLeaveLeaderPrefKey, value);
  }

  /// Mengembalikan true bila `me.php` memuat field `is_leave_leader`.
  static Future<bool> refreshFromMe({http.Client? client}) async {
    final String? token = await resolveToken();
    if (token == null || token.isEmpty) return false;
    final bool ownsClient = client == null;
    final http.Client httpClient = client ?? http.Client();
    try {
      final http.Response response = await httpClient
          .get(
            ApiConfig.uri('me.php'),
            headers: ApiConfig.authHeaders(token),
          )
          .timeout(ApiConfig.requestTimeout);
      if (response.statusCode != 200) return false;
      final dynamic decoded = jsonDecode(response.body);
      final dynamic data = decoded is Map<String, dynamic>
          ? decoded['data']
          : null;
      if (data is! Map<String, dynamic>) return false;
      final bool? value = _optionalBool(data['is_leave_leader']);
      if (value == null) return false;
      await setLeaveLeader(value);
      return true;
    } catch (_) {
      // Status leader lama tetap dipakai bila me.php gagal.
      return false;
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  /// Sinkronkan status Leader setelah login/auto-login. `me.php` adalah sumber
  /// utama; bila field tidak tersedia, daftar `leave_leaders.php` dipakai agar
  /// penunjukan Leader baru langsung terlihat tanpa logout-login ulang.
  static Future<void> refreshLeaderStatus({http.Client? client}) async {
    await resolveIsLeaveLeader();
    final bool meMemilikiFlag = await refreshFromMe(client: client);
    if (isLeaveLeader || meMemilikiFlag) return;
    final int? uid = await resolveUserId();
    if (uid == null) return;
    try {
      final LeaveLeadersResult result = await LeaveLeaderService.fetch(
        client: client,
      );
      final bool found = result.leaders.any(
        (LeaveLeader leader) => leader.userId == uid,
      );
      if (found) await setLeaveLeader(true);
    } catch (_) {
      // Status leader lama tetap dipakai bila daftar leader gagal dimuat.
    }
  }

  static bool isHrRole(String? value) =>
      (value ?? '').trim().toLowerCase() == 'hr';

  /// Employee identity from the value supplied by login.php. No probing and
  /// no synthetic fallback id: if the backend did not supply one, return null.
  static Future<int?> currentEmployeeId() async {
    final int? current = employeeId;
    if (current != null) return current;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final int? stored = _readIntPref(prefs, ApiConfig.employeeIdPrefKey);
    if (stored != null) employeeId = stored;
    return stored;
  }

  static Future<void> logout() => clear();

  static bool isSessionExpiredResponse(int statusCode, dynamic body) {
    if (statusCode != 401) return false;
    final Map<String, dynamic> decoded = _asMap(body);
    final String pesan = (decoded['message'] ?? decoded['error'] ?? '')
        .toString()
        .toLowerCase();
    if (pesan.isEmpty) return true;
    return pesan.contains('sesi login berakhir') ||
        pesan.contains('token tidak valid') ||
        pesan.contains('unauthorized') ||
        pesan.contains('silakan login');
  }

  static Future<bool> handleSessionExpired({
    String? message,
    bool perangkatLain = false,
  }) async {
    final bool hadSession = token != null && token!.trim().isNotEmpty;
    if (_sedangRedirectLogin) return true;
    final GlobalKey<NavigatorState>? navKey = navigatorKey;
    final BuildContext? navContext = navKey?.currentContext;
    // Sesi harus selalu dibersihkan, termasuk saat startup sebelum Navigator
    // tersedia: token kedaluwarsa tidak boleh tetap dipakai.
    await clear();
    if (navContext == null || !navContext.mounted) return hadSession;
    final ScaffoldMessengerState? messenger =
        ScaffoldMessenger.maybeOf(navContext);
    final NavigatorState navigator =
        Navigator.of(navContext, rootNavigator: true);
    _sedangRedirectLogin = true;
    try {
      if (perangkatLain) {
        await showDialog<void>(
          context: navContext,
          barrierDismissible: false,
          builder: (BuildContext ctx) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: const Text('Sesi Berakhir', textAlign: TextAlign.center),
            content: const Text(
              'Akun anda telah di loginkan di perangkat lain',
              textAlign: TextAlign.center,
            ),
            actions: <Widget>[
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('OK'),
                ),
              ),
            ],
          ),
        );
        if (navContext.mounted) {
          navigator.pushNamedAndRemoveUntil(
            '/login',
            (Route<dynamic> _) => false,
          );
        }
        return true;
      }
      final String msg =
          (message ?? 'Sesi login berakhir, silakan login kembali.').trim();
      messenger?.clearSnackBars();
      navigator.pushNamedAndRemoveUntil('/login', (Route<dynamic> _) => false);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final BuildContext? ctx = navKey?.currentContext;
        if (ctx != null) {
          ScaffoldMessenger.maybeOf(ctx)?.showSnackBar(
            SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating),
          );
        }
      });
    } finally {
      Future<void>.delayed(const Duration(milliseconds: 500), () {
        _sedangRedirectLogin = false;
      });
    }
    return true;
  }

  static Future<void> clear() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.remove(userIdPrefKey);
    await prefs.remove('username');
    await prefs.remove('nama_lengkap');
    await prefs.remove('role');
    await prefs.remove(ApiConfig.authTokenPrefKey);
    await prefs.remove(ApiConfig.tokenPrefKey);
    await prefs.remove(ApiConfig.employeeIdPrefKey);
    await prefs.remove(isLeaveLeaderPrefKey);
    await prefs.remove(companyIdPrefKey);
    await prefs.remove(companyCodePrefKey);
    await prefs.remove(companyNamePrefKey);

    userId = null;
    employeeId = null;
    username = null;
    name = null;
    role = null;
    token = null;
    isLeaveLeader = false;
    companyId = null;
    companyCode = null;
    companyName = null;
    try {
      await AppNotificationService.cancelReminders();
    } catch (_) {
      // Pembersihan notifikasi gagal tidak boleh menggagalkan logout.
    }
  }

  static Future<void> _persist(SharedPreferences prefs) async {
    if (userId != null) {
      await prefs.setInt(userIdPrefKey, userId!);
    } else {
      await prefs.remove(userIdPrefKey);
    }
    if (username != null) {
      await prefs.setString('username', username!);
    } else {
      await prefs.remove('username');
    }
    if (name != null) {
      await prefs.setString('nama_lengkap', name!);
    } else {
      await prefs.remove('nama_lengkap');
    }
    if (role != null) {
      await prefs.setString('role', role!);
    } else {
      await prefs.remove('role');
    }
    if (token != null) {
      await prefs.setString(ApiConfig.authTokenPrefKey, token!);
      await prefs.setString(ApiConfig.tokenPrefKey, token!);
    } else {
      await prefs.remove(ApiConfig.authTokenPrefKey);
      await prefs.remove(ApiConfig.tokenPrefKey);
    }
    if (employeeId != null) {
      await prefs.setInt(ApiConfig.employeeIdPrefKey, employeeId!);
    } else {
      await prefs.remove(ApiConfig.employeeIdPrefKey);
    }
    await prefs.setBool(isLeaveLeaderPrefKey, isLeaveLeader);
    if (companyId != null) {
      await prefs.setInt(companyIdPrefKey, companyId!);
    } else {
      await prefs.remove(companyIdPrefKey);
    }
    if (companyCode != null) {
      await prefs.setString(companyCodePrefKey, companyCode!);
    } else {
      await prefs.remove(companyCodePrefKey);
    }
    if (companyName != null) {
      await prefs.setString(companyNamePrefKey, companyName!);
    } else {
      await prefs.remove(companyNamePrefKey);
    }
  }

  static int? _asInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String && value.trim().isNotEmpty) {
      return int.tryParse(value.trim());
    }
    return null;
  }

  static int? _readIntPref(SharedPreferences prefs, String key) {
    return _asInt(prefs.get(key));
  }

  static String? _text(dynamic value) {
    if (value is String && value.trim().isNotEmpty) return value.trim();
    return null;
  }

  static int? get storedEmployeeId => employeeId;

  static bool get isLoggedIn => token != null && token!.trim().isNotEmpty;
  static bool get isSuperAdmin =>
      (role ?? '').trim().toLowerCase() == 'super_admin';
  static bool get isHr => isHrRole(role);
  static bool get isLeader => isLeaveLeader;

  static int? getUserId() => userId;
  static int? getEmployeeId() => employeeId;
  static String? getUsername() => username;
  static String? getName() => name;
  static String? getRole() => role;
  static String? getToken() => token;
  static bool getLeaveLeaderFlag() => isLeaveLeader;
  static int? getCompanyId() => companyId;
  static String? getCompanyCode() => companyCode;
  static String? getCompanyName() => companyName;

  /// Nama tampil ringkas: first name + last name.
  static String? namaDepanBelakang(String? value) {
    final List<String> parts = (value ?? '')
        .trim()
        .split(RegExp(r'\s+'))
        .where((String part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return null;
    if (parts.length == 1) return parts.first;
    return '${parts.first} ${parts.last}';
  }

  static Future<String?> resolveNamaDepanBelakang() async {
    final String? current = name;
    if (current != null && current.trim().isNotEmpty) {
      return namaDepanBelakang(current);
    }
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    return namaDepanBelakang(prefs.getString('nama_lengkap'));
  }
}
