import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/api_config.dart';
import 'app_session.dart';
import 'employee_request.dart';
import 'notification_service.dart';
import 'profile_avatar_store.dart';

class BirthdayPerson {
  const BirthdayPerson({
    required this.nama,
    required this.tanggalLahir,
    this.isSelf = false,
    this.avatarValue,
    this.avatarId,
    this.employeeId,
  });

  final String nama;
  final DateTime tanggalLahir;
  final bool isSelf;
  final String? avatarValue;
  final String? avatarId;
  final int? employeeId;

  DateTime ulangTahunBerikutnya(DateTime now) => DateTime(
        now.year,
        tanggalLahir.month,
        tanggalLahir.day,
      );

  int hariMenuju(DateTime now) {
    final DateTime hariIni = DateTime(now.year, now.month, now.day);
    DateTime target = ulangTahunBerikutnya(now);
    if (target.isBefore(hariIni)) {
      target = DateTime(now.year + 1, tanggalLahir.month, tanggalLahir.day);
    }
    return target.difference(hariIni).inDays;
  }

  int ulangTahunKe(DateTime now) {
    final DateTime hariIni = DateTime(now.year, now.month, now.day);
    DateTime target = ulangTahunBerikutnya(now);
    if (target.isBefore(hariIni)) {
      target = DateTime(now.year + 1, tanggalLahir.month, tanggalLahir.day);
    }
    return target.year - tanggalLahir.year;
  }

  bool isHariIni(DateTime now) => hariMenuju(now) == 0;

  String labelHariIni(DateTime now) {
    final int hari = hariMenuju(now);
    if (hari == 0) return 'Hari ini';
    if (hari == 1) return 'Besok';
    return 'H-$hari';
  }
}

class BirthdayService {
  BirthdayService._();

  static final ValueNotifier<BirthdayPerson?> surprise =
      ValueNotifier<BirthdayPerson?>(null);

  static const String _notifiedKey = 'hr_birthday_notified_date';

  static const List<String> _birthDateKeys = <String>[
    'tanggal_lahir',
    'tgl_lahir',
    'birth_date',
    'birthdate',
    'birthday',
    'dob',
    'date_of_birth',
    'tanggal_lahir_karyawan',
  ];

  static DateTime? parseTanggalLahir(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value;

    final String raw = value.toString().trim();
    if (raw.isEmpty || raw.toLowerCase() == 'null' || raw == '-') return null;

    final DateTime? iso = DateTime.tryParse(raw);
    if (iso != null) return iso;

    final num? epoch = num.tryParse(raw);
    if (epoch != null) {
      final bool inSeconds = epoch.abs() < 100000000000;
      return DateTime.fromMillisecondsSinceEpoch(
        inSeconds ? epoch.toInt() * 1000 : epoch.toInt(),
      );
    }

    for (final String pattern in <String>[
      'dd-MM-yyyy',
      'd-M-yyyy',
      'dd/MM/yyyy',
      'd/M/yyyy',
      'yyyy/MM/dd',
      'dd.MM.yyyy',
    ]) {
      try {
        return DateFormat(pattern).parseLoose(raw);
      } on FormatException {
        continue;
      }
    }

    for (final String locale in <String>['id_ID', 'en_US']) {
      for (final String pattern in <String>[
        'd MMMM yyyy',
        'd MMM yyyy',
      ]) {
        try {
          return DateFormat(pattern, locale).parseLoose(raw);
        } catch (_) {
          continue;
        }
      }
    }

    return null;
  }

  static dynamic tanggalLahirDari(Map<String, dynamic> json) {
    for (final String key in _birthDateKeys) {
      final dynamic value = json[key];
      if (value != null && value.toString().trim().isNotEmpty) return value;
    }
    return null;
  }

  static Future<BirthdayPerson?> fetchProfilSelf({
    http.Client? client,
  }) async {
    final http.Client httpClient = client ?? http.Client();
    try {
      final String? token = await AppSession.resolveToken();
      final int? employeeId = await AppSession.currentEmployeeId();
      final Uri url = employeeId == null
          ? EmployeeRequest.profileSelf()
          : EmployeeRequest.profile(employeeId);
      final http.Response response = await httpClient
          .get(url, headers: ApiConfig.authHeaders(token))
          .timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) return null;

      final dynamic decoded = jsonDecode(response.body);
      dynamic rawData = decoded;
      if (decoded is Map<String, dynamic>) {
        rawData = decoded['data'] ?? decoded['profile'] ?? decoded['result'];
        if (rawData is List && rawData.isNotEmpty) rawData = rawData.first;
      }
      if (rawData is! Map<String, dynamic>) return null;

      final DateTime? tanggal = parseTanggalLahir(tanggalLahirDari(rawData));
      if (tanggal == null) return null;

      final String nama = (rawData['nama_lengkap'] ??
              rawData['full_name'] ??
              rawData['name'] ??
              AppSession.name ??
              'Karyawan')
          .toString()
          .trim();
      final int? userId = await AppSession.resolveUserId();
      final String? avatarImage = await ProfileAvatarStore.loadImage(userId);
      final String? avatarId = await ProfileAvatarStore.load(userId);
      final dynamic rawEmployeeId = rawData['employee_id'] ?? rawData['id'];
      return BirthdayPerson(
        nama: nama.isEmpty ? 'Karyawan' : nama,
        tanggalLahir: tanggal,
        isSelf: true,
        avatarValue: avatarImage,
        avatarId: avatarId,
        employeeId: rawEmployeeId is int
            ? rawEmployeeId
            : int.tryParse(rawEmployeeId?.toString() ?? ''),
      );
    } catch (_) {
      return null;
    }
  }

  static Future<List<BirthdayPerson>> fetchKaryawan({
    http.Client? client,
  }) async {
    final http.Client httpClient = client ?? http.Client();
    try {
      final String? token = await AppSession.resolveToken();
      final http.Response response = await httpClient
          .get(
            ApiConfig.uri('employees.php'),
            headers: ApiConfig.authHeaders(token),
          )
          .timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) return const <BirthdayPerson>[];

      final dynamic decoded = jsonDecode(response.body);
      dynamic raw = decoded;
      if (decoded is Map<String, dynamic>) {
        raw = decoded['data'] ?? decoded['employees'] ?? decoded['result'];
      }
      if (raw is! List) return const <BirthdayPerson>[];

      return raw
          .whereType<Map<String, dynamic>>()
          .map((Map<String, dynamic> json) {
            final DateTime? tanggal =
                parseTanggalLahir(tanggalLahirDari(json));
            if (tanggal == null) return null;
            final String firstName = (json['first_name'] ?? '').toString().trim();
            final String lastName = (json['last_name'] ?? '').toString().trim();
            final String nama = (json['nama_lengkap'] ??
                    json['full_name'] ??
                    json['name'] ??
                    '$firstName $lastName'.trim())
                .toString()
                .trim();
            if (nama.isEmpty) return null;
            final dynamic rawEmployeeId = json['id'] ?? json['employee_id'];
            return BirthdayPerson(
              nama: nama,
              tanggalLahir: tanggal,
              avatarValue: _avatarDari(json),
              employeeId: rawEmployeeId is int
                  ? rawEmployeeId
                  : int.tryParse(rawEmployeeId?.toString() ?? ''),
            );
          })
          .whereType<BirthdayPerson>()
          .toList();
    } catch (_) {
      return const <BirthdayPerson>[];
    }
  }

  static String? _avatarDari(Map<String, dynamic> json) {
    final dynamic raw = json['avatar'] ??
        json['photo'] ??
        json['foto'] ??
        json['photo_url'] ??
        json['avatar_url'] ??
        json['image_url'] ??
        json['gambar'];
    final String value = raw?.toString().trim() ?? '';
    if (value.isEmpty || value.toLowerCase() == 'null') return null;
    if (value.startsWith('data:') ||
        value.startsWith('http') ||
        value.startsWith('assets/')) {
      return value;
    }
    final String? managed = ApiConfig.managedRelativePath(value);
    if (managed != null) {
      return ApiConfig.lampiranProxyUrl(managed);
    }
    return ApiConfig.secureWebUrl(
      'https://hris.deswaintegragroup.id/hris/uploads/$value',
    );
  }

  static Future<List<BirthdayPerson>> loadUpcoming({
    int limit = 3,
    int withinDays = 60,
    http.Client? client,
  }) async {
    final DateTime now = DateTime.now();
    final List<BirthdayPerson> semua = <BirthdayPerson>[];

    final BirthdayPerson? self = await fetchProfilSelf(client: client);
    if (self != null) semua.add(self);
    semua.addAll(await fetchKaryawan(client: client));

    final Map<String, BirthdayPerson> unik = <String, BirthdayPerson>{};
    for (final BirthdayPerson person in semua) {
      final String key = '${person.nama.toLowerCase()}|'
          '${person.tanggalLahir.month}/${person.tanggalLahir.day}';
      unik.putIfAbsent(key, () => person);
    }

    final List<BirthdayPerson> hasil = unik.values.where(
      (BirthdayPerson person) {
        final int hari = person.hariMenuju(now);
        return hari >= 0 && hari <= withinDays;
      },
    ).toList()
      ..sort((BirthdayPerson a, BirthdayPerson b) =>
          a.hariMenuju(now).compareTo(b.hariMenuju(now)));

    if (hasil.length > limit) return hasil.sublist(0, limit);
    return hasil;
  }

  static Future<void> checkAndNotify({http.Client? client}) async {
    try {
      final DateTime now = DateTime.now();
      final String hariIni = DateFormat('yyyy-MM-dd').format(now);
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      if (prefs.getString(_notifiedKey) == hariIni) return;

      final BirthdayPerson? self = await fetchProfilSelf(client: client);
      final List<BirthdayPerson> karyawan = await fetchKaryawan(client: client);
      final List<BirthdayPerson> ulangTahunHariIni = karyawan
          .where((BirthdayPerson person) => person.isHariIni(now))
          .toList();

      if (self != null && self.isHariIni(now)) {
        await AppNotificationService.showBirthday(
          title: 'Selamat Ulang Tahun!',
          body: 'Selamat ulang tahun, ${self.nama}. Semoga harinya menyenangkan.',
        );
        surprise.value = self;
      } else if (ulangTahunHariIni.isNotEmpty) {
        final List<String> nama = ulangTahunHariIni
            .take(3)
            .map((BirthdayPerson person) => person.nama)
            .toList();
        final String sisa = ulangTahunHariIni.length > 3
            ? ' dan ${ulangTahunHariIni.length - 3} lainnya'
            : '';
        await AppNotificationService.showBirthday(
          title: 'Ulang Tahun Karyawan Hari Ini',
          body: '${nama.join(', ')}$sisa merayakan ulang tahun hari ini.',
        );
        surprise.value = ulangTahunHariIni.first;
      }

      await prefs.setString(_notifiedKey, hariIni);
    } catch (_) {
      // Pemeriksaan ulang tahun tidak boleh mengganggu aplikasi.
    }
  }
}
