import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/api_config.dart';
import '../services/absen_error_message.dart';
import '../services/absen_location_service.dart';
import '../services/absen_status.dart';
import '../services/app_session.dart';
import '../services/employee_request.dart';
import '../services/location_service.dart';
import '../services/selfie_storage.dart';
import '../services/work_duration.dart';
import '../theme/app_theme.dart';
import '../widgets/app_toast.dart';
import '../widgets/birthday_card.dart';
import '../widgets/dashboard_welcome.dart';
import '../widgets/glass_app_bar.dart';
import '../widgets/primary_button.dart';
import '../widgets/section_card.dart';
import '../widgets/selfie_preview_card.dart';
import '../widgets/web_camera_capture.dart';
import '../widgets/status_badge.dart';
import 'absen_success_screen.dart';
import 'hr_ticket_screen.dart';
import 'layanan_cuti_screen.dart';
import 'medical_claim_screen.dart';
import 'pay_slip_screen.dart';
import 'performance_management_screen.dart';
import 'resign_request_screen.dart';
import '../widgets/app_refresh_indicator.dart';

class AbsenScreen extends StatefulWidget {
  const AbsenScreen({super.key, this.httpClient, this.positionProvider});

  final http.Client? httpClient;
  final AbsenPositionProvider? positionProvider;

  @override
  State<AbsenScreen> createState() => _AbsenScreenState();
}

class _AbsenScreenState extends State<AbsenScreen> with WidgetsBindingObserver {
  static const String _prefSelfieTanggal = 'absen_selfie_tanggal';
  static const String _prefSelfieMasuk = 'absen_selfie_masuk_path';
  static const String _prefSelfieKedua = 'absen_selfie_kedua_path';
  static const String _prefSelfiePulang = 'absen_selfie_pulang_path';
  static const String _prefSelfieEmployee = 'absen_selfie_employee_id';
  static const String _prefWaktuMasuk = 'absen_waktu_masuk_lengkap';
  static const String _prefWaktuKedua = 'absen_waktu_kedua_lengkap';
  static const String _prefWaktuPulang = 'absen_waktu_pulang_lengkap';
  static const int _selfieDimensiMaksimal = 720;
  static const int _selfieKualitasJpeg = 70;

  final ImagePicker _imagePicker = ImagePicker();
  http.Client? _ownedClient;

  http.Client get _httpClient {
    if (widget.httpClient != null) return widget.httpClient!;
    return _ownedClient ??= http.Client();
  }

  bool _isProcessing = false;
  bool _sudahAbsenMasuk = false;
  bool _sudahAbsenKedua = false;
  bool _sudahAbsenPulang = false; // Tambahan status pulang
  String _tanggalDataAbsen = '';

  String _lokasiTeks = 'Mencari lokasi...';
  String _koordinatTeks = 'Mengambil koordinat...';
  String _jamAbsenTeks = '--:--';
  String _jamAbsenKeduaTeks = '--:--';
  String _jamPulangTeks = '--:--';
  String _jamMasukKerja = '08:00';
  String _jamKeluarKerja = '17:00';
  String _waktuMasukLengkap = '';
  String _waktuKeduaLengkap = '';
  String _waktuPulangLengkap = '';
  String _waktuKerjaTeks = WorkDuration.kosong;
  int? _workingSecondsApi;

  String? _selfieMasukPath;
  String? _selfieKeduaPath;
  String? _selfiePulangPath;
  Uint8List? _selfieMasukBytes;
  Uint8List? _selfieKeduaBytes;
  Uint8List? _selfiePulangBytes;
  String? _selfieMasukUrl;
  String? _selfieKeduaUrl;
  String? _selfiePulangUrl;
  String? _token;
  String _koordinatAbsenTeks = '';
  String _koordinatAbsenKeduaTeks = '';
  String? _statusPulangApi;
  bool _isGpsEnabled = true;
  bool _memintaIzinLokasi = false;
  bool _lokasiPerluIzin = false;
  StreamSubscription<ServiceStatus>? _gpsStatusSubscription;
  Timer? _bannerTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (!kIsWeb) {
      _initGpsStatus();
      _dapatkanLokasi();
    } else {
      _lokasiTeks = 'Ketuk tombol di bawah untuk mengizinkan lokasi';
      _koordinatTeks = '';
      _lokasiPerluIzin = true;
    }
    _muatDataAwal();
    _bannerTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) setState(() {});
    });
  }

  Future<void> _initGpsStatus() async {
    if (kIsWeb) return;
    final bool enabled = await Geolocator.isLocationServiceEnabled();
    if (!mounted) return;
    setState(() => _isGpsEnabled = enabled);
    if (!enabled) {
      _showGpsWarning();
    }
    _gpsStatusSubscription = Geolocator.getServiceStatusStream().listen(
      (ServiceStatus status) {
        if (!mounted) return;
        if (status == ServiceStatus.disabled) {
          setState(() => _isGpsEnabled = false);
          _showGpsWarning();
        } else if (status == ServiceStatus.enabled) {
          setState(() => _isGpsEnabled = true);
          _dapatkanLokasi();
        }
      },
    );
  }

  void _showGpsWarning() {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text('Nyalakan lokasi GPS untuk menggunakan aplikasi')),
      );
  }

  Future<void> _muatDataAwal() async {
    await AppSession.ensureLoaded();
    final String hariIni = _kunciTanggalHariIni();
    await _muatPathSelfieLokal();
    if (_tanggalDataAbsen.isNotEmpty && _tanggalDataAbsen != hariIni) {
      if (mounted) {
        setState(() {
          _tanggalDataAbsen = hariIni;
          _resetStateAbsenLokal();
        });
      }
    } else {
      _tanggalDataAbsen = hariIni;
    }
    await Future.wait<void>(<Future<void>>[
      _cekStatusAbsen(),
      _fetchJamKerja(),
    ]);
  }

  void _resetStateAbsenLokal() {
    _sudahAbsenMasuk = false;
    _sudahAbsenKedua = false;
    _sudahAbsenPulang = false;
    _jamAbsenTeks = '--:--';
    _jamAbsenKeduaTeks = '--:--';
    _jamPulangTeks = '--:--';
    _waktuMasukLengkap = '';
    _waktuKeduaLengkap = '';
    _waktuPulangLengkap = '';
    _waktuKerjaTeks = WorkDuration.kosong;
    _workingSecondsApi = null;
    _selfieMasukPath = null;
    _selfieKeduaPath = null;
    _selfiePulangPath = null;
    _selfieMasukBytes = null;
    _selfieKeduaBytes = null;
    _selfiePulangBytes = null;
    _selfieMasukUrl = null;
    _selfieKeduaUrl = null;
    _selfiePulangUrl = null;
    _koordinatAbsenTeks = '';
    _koordinatAbsenKeduaTeks = '';
    _statusPulangApi = null;
  }

  Future<void> _refreshStatusJikaGantiHari() async {
    final String hariIni = _kunciTanggalHariIni();
    if (_tanggalDataAbsen.isNotEmpty && _tanggalDataAbsen != hariIni) {
      await _muatPathSelfieLokal();
      if (!mounted) return;
      setState(() {
        _tanggalDataAbsen = hariIni;
        _resetStateAbsenLokal();
      });
    }
    await _cekStatusAbsen();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _gpsStatusSubscription?.cancel();
    _bannerTimer?.cancel();
    for (final Timer timer in _timeoutTimers) {
      timer.cancel();
    }
    _timeoutTimers.clear();
    _ownedClient?.close();
    super.dispose();
  }

  final Set<Timer> _timeoutTimers = <Timer>{};

  /// Timeout yang bisa dibatalkan saat widget dilepas, dipakai untuk panggilan
  /// platform lokasi yang bisa menggantung tanpa jawaban.
  Future<T> _timeoutLokasi<T>(Future<T> future, Duration duration) {
    final Completer<T> completer = Completer<T>();
    late final Timer timer;
    timer = Timer(duration, () {
      _timeoutTimers.remove(timer);
      if (!completer.isCompleted) {
        completer.completeError(TimeoutException('Waktu lokasi habis'));
      }
    });
    _timeoutTimers.add(timer);
    future.then(
      (T value) {
        timer.cancel();
        _timeoutTimers.remove(timer);
        if (!completer.isCompleted) completer.complete(value);
      },
      onError: (Object error, StackTrace stack) {
        timer.cancel();
        _timeoutTimers.remove(timer);
        if (!completer.isCompleted) completer.completeError(error, stack);
      },
    );
    return completer.future;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshGpsStatus();
      unawaited(_refreshStatusJikaGantiHari());
    }
  }

  Future<void> _refreshGpsStatus() async {
    final bool enabled = await Geolocator.isLocationServiceEnabled();
    if (!mounted) return;
    if (!enabled) {
      if (_isGpsEnabled) {
        setState(() => _isGpsEnabled = false);
        _showGpsWarning();
      }
    } else {
      if (!_isGpsEnabled) {
        setState(() => _isGpsEnabled = true);
        _dapatkanLokasi();
      }
    }
  }

  DateTime? _batasKerja(String hhmm) {
    final RegExpMatch? m =
        RegExp(r'^(\d{1,2}):(\d{2})').firstMatch(hhmm.trim());
    if (m == null) return null;
    final int h = int.tryParse(m.group(1) ?? '') ?? -1;
    final int min = int.tryParse(m.group(2) ?? '') ?? -1;
    if (h < 0 || h > 23 || min < 0 || min > 59) return null;
    final DateTime now = _wibSekarang();
    return DateTime(now.year, now.month, now.day, h, min)
        .add(const Duration(minutes: 1));
  }

  bool get _isClockOutOverdue {
    if (!_sudahAbsenMasuk || _sudahAbsenPulang || _jamKeluarKerja == '00:00') {
      return false;
    }
    final DateTime? batas = _batasKerja(_jamKeluarKerja);
    return batas != null && DateTime.now().isAfter(batas);
  }

  DateTime _wibSekarang() => DateTime.now().toUtc().add(const Duration(hours: 7));

  String _kunciTanggalHariIni() {
    final DateTime now = _wibSekarang();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  Future<String> _kunciIdentitas() async {
    final int? employeeId = await AppSession.currentEmployeeId();
    if (employeeId != null) return 'emp_$employeeId';
    final int? userId = await AppSession.resolveUserId();
    if (userId != null) return 'user_$userId';
    return 'role_${(await AppSession.resolveRole()) ?? 'unknown'}';
  }

  Future<void> _muatPathSelfieLokal() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String hariIni = _kunciTanggalHariIni();
    final String identitas = await _kunciIdentitas();
    final String? identitasTersimpan = prefs.getString(_prefSelfieEmployee);
    if (prefs.getString(_prefSelfieTanggal) != hariIni ||
        identitasTersimpan != identitas) {
      await prefs.remove(_prefSelfieMasuk);
      await prefs.remove(_prefSelfieKedua);
      await prefs.remove(_prefSelfiePulang);
      await prefs.remove(_prefWaktuMasuk);
      await prefs.remove(_prefWaktuKedua);
      await prefs.remove(_prefWaktuPulang);
      await prefs.setString(_prefSelfieTanggal, hariIni);
      await prefs.setString(_prefSelfieEmployee, identitas);
    }
    if (!mounted) return;
    setState(() {
      _selfieMasukPath = kIsWeb ? null : prefs.getString(_prefSelfieMasuk);
      _selfieKeduaPath = kIsWeb ? null : prefs.getString(_prefSelfieKedua);
      _selfiePulangPath = kIsWeb ? null : prefs.getString(_prefSelfiePulang);
      final String masukTersimpan = prefs.getString(_prefWaktuMasuk) ?? '';
      final String keduaTersimpan = prefs.getString(_prefWaktuKedua) ?? '';
      final String pulangTersimpan = prefs.getString(_prefWaktuPulang) ?? '';
      if (_waktuMasukLengkap.isEmpty) _waktuMasukLengkap = masukTersimpan;
      if (_waktuKeduaLengkap.isEmpty) _waktuKeduaLengkap = keduaTersimpan;
      if (_waktuPulangLengkap.isEmpty) _waktuPulangLengkap = pulangTersimpan;
      _waktuKerjaTeks = _hitungWaktuKerja();
    });
  }

  int? _detikDari(dynamic value) {
    if (value is num) return value.round();
    return int.tryParse(value?.toString().trim() ?? '');
  }

  Map<String, dynamic> _mapDataRespons(String body) {
    try {
      final dynamic decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        final dynamic nested = decoded['data'] ?? decoded['result'];
        if (nested is Map<String, dynamic>) return nested;
        return decoded;
      }
    } on FormatException {
      return <String, dynamic>{};
    }
    return <String, dynamic>{};
  }

  String _hitungWaktuKerja() {
    final String masuk = _waktuMasukLengkap.trim();
    final String pulang = _waktuPulangLengkap.trim();
    final bool waktuLengkap = masuk.isNotEmpty && pulang.isNotEmpty;

    Duration? selisihLokal;
    if (waktuLengkap) {
      final DateTime? waktuMasuk = WorkDuration.parse(masuk);
      final DateTime? waktuPulang = WorkDuration.parse(pulang);
      if (waktuMasuk != null && waktuPulang != null) {
        final Duration selisih = waktuPulang.difference(waktuMasuk);
        if (!selisih.isNegative && selisih.inMilliseconds > 0) {
          selisihLokal = selisih;
        }
      }
    }

    if (_sudahAbsenPulang &&
        _workingSecondsApi != null &&
        _workingSecondsApi! > 0) {
      return WorkDuration.format(Duration(seconds: _workingSecondsApi!));
    }

    if (selisihLokal != null) {
      return WorkDuration.format(selisihLokal);
    }

    final String jamMasuk = _jamAbsenTeks.replaceAll(' WIB', '').trim();
    final String jamPulang = _jamPulangTeks.replaceAll(' WIB', '').trim();
    if (jamMasuk.isNotEmpty &&
        jamMasuk != '--:--' &&
        jamPulang.isNotEmpty &&
        jamPulang != '--:--') {
      final DateTime? masukJam = WorkDuration.parse(jamMasuk);
      final DateTime? pulangJam = WorkDuration.parse(jamPulang);
      if (masukJam != null && pulangJam != null) {
        Duration selisih = pulangJam.difference(masukJam);
        if (selisih.isNegative) selisih += const Duration(days: 1);
        if (!selisih.isNegative && selisih.inMilliseconds > 0) {
          return WorkDuration.format(selisih);
        }
      }
    }

    return WorkDuration.format(Duration.zero);
  }

  void _terapkanWaktuPulangDariRespons(String body) {
    if (!mounted) return;
    final Map<String, dynamic> data = _mapDataRespons(body);
    final String pulang = _teksDari(
      data['waktu_pulang_lengkap'] ??
          data['clock_out'] ??
          data['waktu_pulang'] ??
          data['jam_pulang_lengkap'] ??
          data['check_out'],
    );
    final int? detik = _detikDari(
      data['working_seconds'] ??
          data['workingSeconds'] ??
          data['worked_seconds'] ??
          data['total_work_seconds'] ??
          data['lama_kerja_detik'],
    );
    if (!mounted) return;
    setState(() {
      if (pulang.isNotEmpty) _waktuPulangLengkap = pulang;
      if (detik != null) _workingSecondsApi = detik;
      _sudahAbsenPulang = true;
      _waktuKerjaTeks = _hitungWaktuKerja();
    });
  }

  Future<void> _simpanWaktuLokal(String jenis, DateTime waktu) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefSelfieTanggal, _kunciTanggalHariIni());
    await prefs.setString(_prefSelfieEmployee, await _kunciIdentitas());
    final String timestamp =
        '${waktu.year}-${waktu.month.toString().padLeft(2, '0')}-'
        '${waktu.day.toString().padLeft(2, '0')} '
        '${waktu.hour.toString().padLeft(2, '0')}:'
        '${waktu.minute.toString().padLeft(2, '0')}:'
        '${waktu.second.toString().padLeft(2, '0')}';
    final String key = switch (jenis) {
      'masuk' => _prefWaktuMasuk,
      'kedua' => _prefWaktuKedua,
      _ => _prefWaktuPulang,
    };
    await prefs.setString(key, timestamp);
    if (!mounted) return;
    setState(() {
      if (jenis == 'masuk') {
        _waktuMasukLengkap = timestamp;
      } else if (jenis == 'kedua') {
        _waktuKeduaLengkap = timestamp;
      } else {
        _waktuPulangLengkap = timestamp;
      }
      _waktuKerjaTeks = _hitungWaktuKerja();
    });
  }

  Future<void> _simpanSelfieLokal(
    String jenis,
    XFile? photo,
    Uint8List bytes,
  ) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefSelfieTanggal, _kunciTanggalHariIni());
    await prefs.setString(_prefSelfieEmployee, await _kunciIdentitas());
    String? path;
    if (!kIsWeb) {
      final String key = switch (jenis) {
        'masuk' => _prefSelfieMasuk,
        'kedua' => _prefSelfieKedua,
        _ => _prefSelfiePulang,
      };
      if (photo != null) {
        path = await SelfieStorage.save(
          photo,
          jenis: jenis,
          takenAt: DateTime.now(),
        );
      }
      if (path != null) await prefs.setString(key, path);
    }
    if (!mounted) return;
    setState(() {
      if (jenis == 'masuk') {
        _selfieMasukPath = path;
        _selfieMasukBytes = bytes;
      } else if (jenis == 'kedua') {
        _selfieKeduaPath = path;
        _selfieKeduaBytes = bytes;
      } else {
        _selfiePulangPath = path;
        _selfiePulangBytes = bytes;
      }
    });
  }

  String _tanggalHariIni() {
    const List<String> hari = <String>[
      'Senin',
      'Selasa',
      'Rabu',
      'Kamis',
      'Jumat',
      'Sabtu',
      'Minggu',
    ];
    const List<String> bulan = <String>[
      'Januari',
      'Februari',
      'Maret',
      'April',
      'Mei',
      'Juni',
      'Juli',
      'Agustus',
      'September',
      'Oktober',
      'November',
      'Desember',
    ];
    final DateTime now = _wibSekarang();
    return '${hari[now.weekday - 1]}, ${now.day} ${bulan[now.month - 1]} ${now.year}';
  }

  String? _formatJamKerja(dynamic nilai) {
    if (nilai == null) return null;
    final String teks = nilai.toString().trim();
    if (teks.isEmpty) return null;
    final RegExpMatch? match = RegExp(
      r'(\d{1,2}):(\d{2})(?::(\d{2})(?:\.(\d{1,6}))?)?',
    ).firstMatch(teks);
    if (match == null) return null;
    final int jam = int.tryParse(match.group(1) ?? '') ?? -1;
    final int menit = int.tryParse(match.group(2) ?? '') ?? -1;
    final int detik = int.tryParse(match.group(3) ?? '0') ?? 0;
    if (jam < 0 || jam > 23 || menit < 0 || menit > 59 || detik < 0 || detik > 59) {
      return null;
    }
    final String jamTeks =
        '${jam.toString().padLeft(2, '0')}:${menit.toString().padLeft(2, '0')}';
    return jamTeks;
  }

  String? _formatJamDenganDetik(dynamic nilai) {
    if (nilai == null) return null;
    final String teks = nilai.toString().trim();
    if (teks.isEmpty) return null;
    final RegExpMatch? match = RegExp(
      r'(\d{1,2}):(\d{2})(?::(\d{2})(?:\.(\d{1,6}))?)?',
    ).firstMatch(teks);
    if (match == null) return null;
    final int jam = int.tryParse(match.group(1) ?? '') ?? -1;
    final int menit = int.tryParse(match.group(2) ?? '') ?? -1;
    final int detik = int.tryParse(match.group(3) ?? '0') ?? 0;
    if (jam < 0 || jam > 23 || menit < 0 || menit > 59 || detik < 0 || detik > 59) {
      return null;
    }
    return '${jam.toString().padLeft(2, '0')}:${menit.toString().padLeft(2, '0')}:${detik.toString().padLeft(2, '0')}';
  }

  Future<void> _fetchJamKerja() async {
    try {
      await AppSession.ensureLoaded();
      final String? token = await AppSession.resolveToken();
      final response = await _httpClient
          .get(
            Uri.parse('${ApiConfig.baseUrl}/get_jam_kerja.php'),
            headers: ApiConfig.authHeaders(token),
          )
          .timeout(const Duration(seconds: 25));

      if (response.statusCode != 200) return;

      final dynamic decoded = jsonDecode(response.body);
      dynamic data = decoded;

      if (decoded is Map<String, dynamic>) {
        final dynamic nested = decoded['data'];
        if (nested is Map<String, dynamic>) {
          data = nested;
        } else if (nested is List &&
            nested.isNotEmpty &&
            nested.first is Map<String, dynamic>) {
          data = nested.first;
        }
      }

      if (data is! Map<String, dynamic>) return;

      final String? jamMasuk = _formatJamKerja(data['jam_masuk']);
      final String? jamKeluar = _formatJamKerja(data['jam_keluar']);

      if (!mounted) return;
      setState(() {
        _jamMasukKerja = jamMasuk ?? '08:00';
        _jamKeluarKerja = jamKeluar ?? '17:00';
      });
    } catch (e) {
      debugPrint('Gagal memuat jam kerja: $e');
    }
  }

  String _teksDari(dynamic nilai) {
    if (nilai == null) return '';
    final String teks = nilai.toString().trim();
    if (teks.isEmpty || teks == '-' || teks.toLowerCase() == 'null') return '';
    return teks;
  }

  String? _urlSelfieServer(
    dynamic nilai,
    dynamic idAbsen, {
    bool pulang = false,
    bool kedua = false,
  }) {
    final String teks = _teksDari(nilai);
    if (teks.isEmpty) return null;

    Uri? uri;
    if (teks.startsWith('http://') || teks.startsWith('https://')) {
      uri = Uri.tryParse(teks);
    } else if (teks.startsWith('/')) {
      uri = Uri.parse(ApiConfig.baseUrl).resolve(teks);
    } else {
      uri = ApiConfig.uri('').resolve(teks);
    }
    if (uri == null || !uri.hasScheme) return null;

    final Map<String, String> params = Map<String, String>.from(
      uri.queryParameters,
    );
    final String id = _teksDari(idAbsen);
    if ((params['id'] ?? '').isEmpty && id.isNotEmpty && id != '0') {
      params['id'] = id;
    }
    if (kedua && (params['type'] ?? '').isEmpty) {
      params['type'] = 'second_clock_in';
    } else if (pulang && (params['type'] ?? '').isEmpty) {
      params['type'] = 'out';
    }
    if ((params['id'] ?? '').isEmpty) return null;

    final Uri finalUri = uri.path.endsWith('selfie.php')
        ? uri.replace(queryParameters: params)
        : ApiConfig.uri('selfie.php').replace(queryParameters: params);
    return finalUri.toString();
  }

  Future<void> _cekStatusAbsen() async {
    await AppSession.ensureLoaded();
    final int? employeeId = await AppSession.currentEmployeeId();
    final Uri statusUri = ApiConfig.uri('status_absen.php').replace(
      queryParameters: employeeId == null
          ? <String, String>{}
          : <String, String>{'employee_id': employeeId.toString()},
    );

    final String? token = await AppSession.resolveToken();
    if (!mounted) return;
    setState(() => _token = token);

    try {
      final response = await _httpClient
          .get(statusUri, headers: ApiConfig.authHeaders(token))
          .timeout(const Duration(seconds: 25));
      if (response.statusCode == 200) {
        final dynamic decoded = jsonDecode(response.body);
        dynamic data = decoded;
        if (decoded is Map<String, dynamic>) {
          final dynamic nested = decoded['data'] ?? decoded['result'];
          if (nested is Map<String, dynamic>) data = nested;
        }
        if (data is! Map<String, dynamic>) return;
        if (mounted) {
          setState(() {
            _tanggalDataAbsen = _kunciTanggalHariIni();
            _sudahAbsenMasuk = data['sudah_masuk'] == true;
            _sudahAbsenKedua = data['has_second_clock_in'] == true ||
                data['sudah_kedua'] == true ||
                data['sudah_masuk_kedua'] == true ||
                data['second_clock_in'] != null;
            _sudahAbsenPulang = data['sudah_pulang'] == true;

            final String? jamMasuk = _formatJamDenganDetik(data['jam_masuk']);
            _jamAbsenTeks = jamMasuk == null ? '--:--' : '$jamMasuk WIB';
            final String? jamKedua =
                _formatJamDenganDetik(data['second_clock_in'] ?? data['jam_kedua']);
            _jamAbsenKeduaTeks = jamKedua == null ? '--:--' : '$jamKedua WIB';
            final String? jamPulang = _formatJamDenganDetik(data['jam_pulang']);
            _jamPulangTeks = jamPulang == null ? '--:--' : '$jamPulang WIB';
            _statusPulangApi = _teksDari(
              data['status_pulang'] ??
                  data['status_pulang_label'] ??
                  data['keterangan_pulang'],
            );

            final String masukLengkap = _teksDari(
              data['waktu_masuk_lengkap'] ??
                  data['waktu_masuk'] ??
                  data['jam_masuk_lengkap'] ??
                  data['waktu_lokal'],
            );
            if (masukLengkap.isNotEmpty) _waktuMasukLengkap = masukLengkap;
            final String keduaLengkap = _teksDari(
              data['waktu_kedua_lengkap'] ??
                  data['second_clock_in_lengkap'] ??
                  data['second_clock_in'],
            );
            if (keduaLengkap.isNotEmpty) _waktuKeduaLengkap = keduaLengkap;
            final String pulangLengkap = _teksDari(
              data['waktu_pulang_lengkap'] ??
                  data['waktu_pulang'] ??
                  data['jam_pulang_lengkap'] ??
                  data['jam_keluar_lengkap'],
            );
            if (pulangLengkap.isNotEmpty) _waktuPulangLengkap = pulangLengkap;
            final int? detikKerja = _detikDari(
              data['working_seconds'] ??
                  data['workingSeconds'] ??
                  data['worked_seconds'] ??
                  data['total_work_seconds'] ??
                  data['lama_kerja_detik'],
            );
            if (detikKerja != null) _workingSecondsApi = detikKerja;
            _waktuKerjaTeks = _hitungWaktuKerja();

            final dynamic idAbsen =
                data['attendance_id'] ??
                data['absen_id'] ??
                data['id'] ??
                data['id_masuk'];
            _selfieMasukUrl = _sudahAbsenMasuk
                ? _urlSelfieServer(
                    data['selfie_in_url'] ??
                        data['selfie_masuk_url'] ??
                        data['selfie_in'] ??
                        data['selfie_masuk'] ??
                        data['selfie_path'],
                    idAbsen,
                  )
                : null;
            _selfieKeduaUrl = _sudahAbsenKedua
                ? _urlSelfieServer(
                    data['second_selfie_url'] ??
                        data['selfie_second_url'] ??
                        data['selfie_kedua_url'] ??
                        data['second_selfie'],
                    data['second_attendance_id'] ??
                        data['attendance_id_kedua'] ??
                        data['absen_id_kedua'] ??
                        idAbsen,
                    kedua: true,
                  )
                : null;
            _selfiePulangUrl = _sudahAbsenPulang
                ? _urlSelfieServer(
                    data['selfie_out_url'] ??
                        data['selfie_pulang_url'] ??
                        data['selfie_out'] ??
                        data['selfie_pulang'] ??
                        data['selfie_path'],
                    data['attendance_id_pulang'] ??
                        data['absen_id_pulang'] ??
                        idAbsen,
                    pulang: true,
                  )
                : null;

            final String lat = _teksDari(data['latitude'] ?? data['lat']);
            final String lng = _teksDari(
              data['longitude'] ?? data['lng'] ?? data['lon'],
            );
            if (lat.isNotEmpty && lng.isNotEmpty) {
              _koordinatAbsenTeks = '$lat, $lng';
            }
            final String latKedua = _teksDari(
              data['second_latitude'] ?? data['latitude_kedua'] ?? data['lat_kedua'],
            );
            final String lngKedua = _teksDari(
              data['second_longitude'] ??
                  data['longitude_kedua'] ??
                  data['lng_kedua'] ??
                  data['lon_kedua'],
            );
            if (latKedua.isNotEmpty && lngKedua.isNotEmpty) {
              _koordinatAbsenKeduaTeks = '$latKedua, $lngKedua';
            }
          });
          await _bersihkanSelfieLokalSesuaiServer();
        }
      } else if (response.statusCode == 401) {
        await _handleUnauthorized();
      }
    } catch (e) {
      debugPrint('Gagal cek status absen: $e');
    }
  }

  Future<void> _bersihkanSelfieLokalSesuaiServer() async {
    if (_sudahAbsenMasuk && _sudahAbsenKedua && _sudahAbsenPulang) return;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    bool berubah = false;
    if (!_sudahAbsenMasuk) {
      final String? path = prefs.getString(_prefSelfieMasuk);
      if (path != null) await _hapusFileSelfie(path);
      if (prefs.containsKey(_prefSelfieMasuk)) await prefs.remove(_prefSelfieMasuk);
      berubah = true;
    }
    if (!_sudahAbsenKedua) {
      final String? path = prefs.getString(_prefSelfieKedua);
      if (path != null) await _hapusFileSelfie(path);
      if (prefs.containsKey(_prefSelfieKedua)) await prefs.remove(_prefSelfieKedua);
      if (prefs.containsKey(_prefWaktuKedua)) await prefs.remove(_prefWaktuKedua);
      berubah = true;
    }
    if (!_sudahAbsenPulang) {
      final String? path = prefs.getString(_prefSelfiePulang);
      if (path != null) await _hapusFileSelfie(path);
      if (prefs.containsKey(_prefSelfiePulang)) await prefs.remove(_prefSelfiePulang);
      berubah = true;
    }
    if (!mounted || !berubah) return;
    setState(() {
      if (!_sudahAbsenMasuk) {
        _selfieMasukPath = null;
        _selfieMasukBytes = null;
        _selfieMasukUrl = null;
      }
      if (!_sudahAbsenKedua) {
        _selfieKeduaPath = null;
        _selfieKeduaBytes = null;
        _selfieKeduaUrl = null;
        _jamAbsenKeduaTeks = '--:--';
        _waktuKeduaLengkap = '';
        _koordinatAbsenKeduaTeks = '';
          }
      if (!_sudahAbsenPulang) {
        _selfiePulangPath = null;
        _selfiePulangBytes = null;
        _selfiePulangUrl = null;
      }
    });
  }

  Future<void> _hapusFileSelfie(String path) async {
    if (kIsWeb) return;
    try {
      await SelfieStorage.deletePath(path);
    } catch (_) {}
  }

  Future<void> _dapatkanLokasi({bool dariTombol = false}) async {
    if (_memintaIzinLokasi) return;
    if (mounted) setState(() => _memintaIzinLokasi = dariTombol);
    try {
      final bool serviceEnabled = await _timeoutLokasi(
        Geolocator.isLocationServiceEnabled(),
        const Duration(seconds: 6),
      );
      if (!serviceEnabled) {
        if (!mounted) return;
        setState(() {
          _isGpsEnabled = false;
          _lokasiPerluIzin = false;
          _lokasiTeks = kIsWeb
              ? 'Layanan lokasi tidak aktif'
              : 'GPS Tidak Aktif';
          _koordinatTeks = kIsWeb
              ? 'Aktifkan lokasi di perangkat/browser Anda'
              : 'Aktifkan GPS di HP Anda';
        });
        if (dariTombol && !kIsWeb) {
          await Geolocator.openLocationSettings();
        }
        return;
      }
      if (mounted && !_isGpsEnabled) {
        setState(() => _isGpsEnabled = true);
      }

      LocationPermission permission = await _timeoutLokasi(
        Geolocator.checkPermission(),
        const Duration(seconds: 6),
      );
      if (kIsWeb &&
          permission == LocationPermission.unableToDetermine &&
          !dariTombol) {
        if (!mounted) return;
        setState(() {
          _lokasiPerluIzin = true;
          _lokasiTeks = 'Ketuk tombol di bawah untuk mengizinkan lokasi';
          _koordinatTeks = '';
        });
        return;
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.unableToDetermine) {
        if (kIsWeb && !dariTombol) {
          if (!mounted) return;
          setState(() {
            _lokasiPerluIzin = true;
            _lokasiTeks = 'Klik tombol di bawah untuk mengizinkan akses lokasi';
            _koordinatTeks = '';
          });
          return;
        }
        permission = await _timeoutLokasi(
          Geolocator.requestPermission(),
          const Duration(seconds: 6),
        );
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (!mounted) return;
        if (kIsWeb) {
          setState(() {
            _lokasiPerluIzin = true;
            _lokasiTeks = dariTombol
                ? 'Izin lokasi situs diblokir browser'
                : 'Klik tombol di bawah untuk mengizinkan akses lokasi';
            _koordinatTeks = '';
          });
          if (dariTombol) {
            _tampilkanPanduanIzinLokasiWeb();
          }
        } else {
          setState(() {
            _lokasiPerluIzin = true;
            _lokasiTeks = 'Izin lokasi belum diberikan';
            _koordinatTeks = permission == LocationPermission.deniedForever
                ? 'Aktifkan izin lokasi lewat pengaturan aplikasi'
                : 'Izinkan akses lokasi untuk melanjutkan absensi';
          });
          if (dariTombol && permission == LocationPermission.deniedForever && !kIsWeb) {
            await Geolocator.openAppSettings();
          }
        }
        return;
      }

      Position position;
      try {
        position = await _timeoutLokasi(
          Geolocator.getCurrentPosition(
            locationSettings: LocationSettings(
              accuracy: kIsWeb ? LocationAccuracy.medium : LocationAccuracy.high,
              timeLimit: const Duration(seconds: 8),
            ),
          ),
          const Duration(seconds: 10),
        );
      } catch (e) {
        if (!kIsWeb) {
          final Position? lastKnown = await Geolocator.getLastKnownPosition();
          if (lastKnown != null) {
            position = lastKnown;
          } else {
            rethrow;
          }
        } else {
          rethrow;
        }
      }

      if (!mounted) return;
      setState(() {
        _lokasiPerluIzin = false;
        _koordinatTeks =
            '${position.latitude.toStringAsFixed(6)}, ${position.longitude.toStringAsFixed(6)}';
        _lokasiTeks = 'Mencari nama jalan...';
      });

      try {
        final Uri url = Uri.parse(
          'https://nominatim.openstreetmap.org/reverse?format=jsonv2&lat=${position.latitude}&lon=${position.longitude}',
        );
        final http.Response response = await http.get(
          url,
          headers: const <String, String>{'User-Agent': 'HRIS-Mobile-App'},
        ).timeout(const Duration(seconds: 8));
        if (response.statusCode == 200) {
          final dynamic data = jsonDecode(response.body);
          String displayName = '';
          if (data is Map<String, dynamic>) {
            final dynamic address = data['address'];
            if (address is Map<String, dynamic>) {
              displayName = _teksDari(
                address['road'] ??
                    address['village'] ??
                    address['suburb'] ??
                    address['city_district'] ??
                    address['city'] ??
                    address['town'],
              );
            }
            if (displayName.isEmpty) displayName = _teksDari(data['display_name']);
          }
          if (mounted && displayName.trim().isNotEmpty) {
            setState(() {
              _lokasiTeks = displayName.split(',')[0].trim();
            });
          } else if (mounted) {
            setState(() => _lokasiTeks = kIsWeb ? 'Lokasi Terverifikasi GPS' : 'Lokasi terdeteksi');
          }
        } else if (mounted) {
          setState(() => _lokasiTeks = kIsWeb ? 'Lokasi Terverifikasi GPS' : 'Lokasi terdeteksi');
        }
      } catch (_) {
        if (mounted) {
          setState(() => _lokasiTeks = kIsWeb ? 'Lokasi Terverifikasi GPS' : 'Lokasi terdeteksi');
        }
      }
    } catch (e) {
      if (!mounted) return;
      if (kIsWeb) {
        setState(() {
          _lokasiPerluIzin = true;
          _lokasiTeks = dariTombol
              ? 'Gagal mendapatkan lokasi. Muat ulang lokasi.'
              : 'Klik tombol di bawah untuk mengizinkan akses lokasi';
          _koordinatTeks = 'Pastikan izin lokasi situs diizinkan di Safari/Chrome iPhone.';
        });
      } else {
        setState(() {
          _lokasiTeks = 'Gagal Mendapatkan Lokasi';
          _koordinatTeks = 'Pastikan Anda di area terbuka';
        });
      }
    } finally {
      if (mounted && _memintaIzinLokasi) {
        setState(() => _memintaIzinLokasi = false);
      }
    }
  }

  void _tampilkanPanduanIzinLokasiWeb() {
    if (!mounted) return;
    showModalBottomSheet<void>(
      context: context,
      builder: (BuildContext ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text(
                  'Izin Lokasi Diblokir',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Izin lokasi situs diblokir browser. Ketuk ikon pengaturan/AA di bilah alamat browser → Pengaturan Situs Web → Lokasi → Izinkan, lalu tekan Coba Lagi.',
                ),
                const SizedBox(height: 16),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        child: const Text('Tutup'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          _dapatkanLokasi(dariTombol: true);
                        },
                        icon: const Icon(Icons.my_location),
                        label: const Text('Coba Lagi'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<Position> _ambilPosisiAbsen() =>
      AbsenLocationService.ambilPosisiTerbaru(
        provider: widget.positionProvider,
      );

  Future<void> _tandaiLokasiTerdekat(Position position) async {
    try {
      final List<LocationItem> locations =
          await AbsenLocationService.muatLokasiKantor(client: _httpClient);
      final AbsenLocationInfo? info = AbsenLocationService.lokasiTerdekat(
        latitude: position.latitude,
        longitude: position.longitude,
        accuracyMeter: position.accuracy,
        locations: locations,
      );
      if (!mounted || info == null) return;
      final String jarak = '${info.distanceMeter.round()} m';
      setState(() {
        _lokasiTeks = info.withinRadius
            ? '${info.location.name} ($jarak)'
            : 'Terdekat: ${info.location.name} ($jarak)';
      });
    } catch (_) {}
  }

  Future<Uint8List?> _siapkanSelfieBytes(XFile photo) async {
    try {
      final Uint8List rawBytes = await photo.readAsBytes().timeout(
        const Duration(seconds: 60),
      );
      final Uint8List? hasil = _kompresSelfieBytes(rawBytes);
      if (hasil != null) return hasil;
    } catch (e) {
      debugPrint('Gagal memproses selfie: $e');
    }
    try {
      final Uint8List fallback = await photo.readAsBytes().timeout(
        const Duration(seconds: 60),
      );
      if (fallback.isEmpty || fallback.length > 2 * 1024 * 1024) return null;
      return fallback;
    } catch (_) {
      return null;
    }
  }

  Uint8List? _kompresSelfieBytes(Uint8List rawBytes) {
    if (rawBytes.isEmpty) return null;
    final img.Image? decoded = img.decodeImage(rawBytes);
    if (decoded == null) {
      if (rawBytes.length > 2 * 1024 * 1024) return null;
      return rawBytes;
    }
    List<int> bytes;
    int width = decoded.width;
    int height = decoded.height;
    if (width > _selfieDimensiMaksimal || height > _selfieDimensiMaksimal) {
      final double skala =
          _selfieDimensiMaksimal / (width > height ? width : height);
      width = (width * skala).round();
      height = (height * skala).round();
      final img.Image resized = img.copyResize(
        decoded,
        width: width,
        height: height,
      );
      bytes = img.encodeJpg(resized, quality: _selfieKualitasJpeg);
    } else {
      bytes = img.encodeJpg(decoded, quality: _selfieKualitasJpeg);
    }
    final Uint8List out = Uint8List.fromList(bytes);
    if (out.isEmpty || out.length > 2 * 1024 * 1024) return null;
    return out;
  }

  Future<Uint8List?> _ambilSelfieUntukAbsen() async {
    if (kIsWeb) {
      final Uint8List? dariKamera = await ambilFotoKameraWeb(context);
      if (dariKamera != null && dariKamera.isNotEmpty) {
        return _kompresSelfieBytes(dariKamera);
      }
      return null;
    }
    final XFile? photo = await _imagePicker
        .pickImage(
          source: ImageSource.camera,
          preferredCameraDevice: CameraDevice.front,
          imageQuality: _selfieKualitasJpeg,
          maxWidth: _selfieDimensiMaksimal.toDouble(),
          maxHeight: _selfieDimensiMaksimal.toDouble(),
        )
        .timeout(const Duration(seconds: 90));
    if (photo == null) return null;
    return _siapkanSelfieBytes(photo);
  }

  Future<void> _handleAbsenMasuk() async {
    if (_isProcessing) return;
    setState(() => _isProcessing = true);
    try {
      await AppSession.ensureLoaded();
      final bool gpsEnabled = await Geolocator.isLocationServiceEnabled();
      if (!gpsEnabled) {
        if (mounted) {
          setState(() => _isGpsEnabled = false);
          _showGpsWarning();
        }
        return;
      }
      final String? role = await AppSession.resolveRole();
      final bool hr = AppSession.isHrRole(role);
      final int? employeeId = await AppSession.currentEmployeeId();
      final int? userId = await AppSession.resolveUserId();
      if (userId == null && employeeId == null) {
        if (!mounted) return;
        _showMessage(EmployeeRequest.absenUnavailableMessage(role));
        return;
      }

      final bool hasLocationPermission = await _ensureLocationPermission();
      if (!mounted) return;
      if (!hasLocationPermission) return;

      late final Position position;
      try {
        position = await _ambilPosisiAbsen();
      } on LocationServiceDisabledException {
        _showMessage(
          'Layanan lokasi tidak aktif. Aktifkan GPS terlebih dahulu.',
        );
        return;
      } on PermissionDeniedException {
        _showMessage('Izin lokasi diperlukan untuk melakukan absensi.');
        return;
      } catch (e) {
        _showMessage(
          'Gagal memperoleh koordinat GPS: $e. Pastikan berada di area '
          'terbuka dengan sinyal GPS yang baik.',
        );
        return;
      }
      if (!mounted) return;

      if (!position.latitude.isFinite ||
          !position.longitude.isFinite ||
          position.latitude < -90 ||
          position.latitude > 90 ||
          position.longitude < -180 ||
          position.longitude > 180) {
        _showMessage('Koordinat GPS tidak valid. Absensi dibatalkan.');
        return;
      }

      setState(() {
        _koordinatTeks =
            '${position.latitude.toStringAsFixed(6)}, '
            '${position.longitude.toStringAsFixed(6)}';
        _lokasiTeks = 'Lokasi terverifikasi';
      });
      unawaited(_tandaiLokasiTerdekat(position));

      final Uint8List? selfieBytes = await _ambilSelfieUntukAbsen();
      if (!mounted) return;
      if (selfieBytes == null) {
        _showMessage('Pengambilan foto dibatalkan.');
        return;
      }

      final now = DateTime.now();
      final String tanggalLokal =
          "${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}";
      final String waktuLokal =
          "${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}";

      final String selfieDataUrl =
          'data:image/jpeg;base64,${base64Encode(selfieBytes)}';
      final http.Response response = await EmployeeRequest.postJsonWithAuth(
        Uri.parse(
          '${ApiConfig.baseUrl}/${hr ? 'absen_admin.php' : 'absen.php'}',
        ),
        hr
            ? EmployeeRequest.absenMasukAdmin(
                userId: userId,
                employeeId: employeeId,
                latitude: position.latitude,
                longitude: position.longitude,
                tanggalLokal: tanggalLokal,
                waktuLokal: waktuLokal,
                accuracy: position.accuracy,
                selfie: selfieDataUrl,
              )
            : EmployeeRequest.absenMasuk(
                employeeId: employeeId,
                userId: userId,
                latitude: position.latitude,
                longitude: position.longitude,
                tanggalLokal: tanggalLokal,
                waktuLokal: waktuLokal,
                accuracy: position.accuracy,
                selfie: selfieDataUrl,
              ),
        client: _httpClient,
      );

      if (!mounted) return;
      if (response.statusCode == 401) {
        await _handleUnauthorized();
        return;
      }
      if (response.statusCode == 403) {
        _showMessage(
          pesanGagalAbsen(response.body, statusCode: response.statusCode),
        );
        return;
      }

      if (response.statusCode == 201) {
        await _simpanSelfieLokal('masuk', null, selfieBytes);
        await _simpanWaktuLokal('masuk', now);
        await _cekStatusAbsen();
        if (!mounted) return;

        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => AbsenSuccessScreen(
              photoPath: _selfieMasukPath,
              photoBytes: selfieBytes,
              latitude: position.latitude,
              longitude: position.longitude,
              takenAt: now,
              jamMasuk: _jamAbsenTeks,
              jamMulaiKerja: _jamMasukKerja,
            ),
          ),
        );
      } else {
        _showMessage(
          pesanGagalAbsen(response.body, statusCode: response.statusCode),
        );
      }
    } catch (e) {
      if (mounted) _showMessage('Terjadi kesalahan: $e');
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Future<void> _handleAbsenKedua() async {
    if (_isProcessing) return;
    setState(() => _isProcessing = true);
    try {
      await AppSession.ensureLoaded();
      final bool gpsEnabled = await Geolocator.isLocationServiceEnabled();
      if (!gpsEnabled) {
        if (mounted) {
          setState(() => _isGpsEnabled = false);
          _showGpsWarning();
        }
        return;
      }
      final String? role = await AppSession.resolveRole();
      final bool hr = AppSession.isHrRole(role);
      final int? employeeId = await AppSession.currentEmployeeId();
      final int? userId = await AppSession.resolveUserId();
      if (userId == null && employeeId == null) {
        if (!mounted) return;
        _showMessage(EmployeeRequest.absenUnavailableMessage(role));
        return;
      }

      final bool hasLocationPermission = await _ensureLocationPermission();
      if (!mounted) return;
      if (!hasLocationPermission) return;

      late final Position position;
      try {
        position = await _ambilPosisiAbsen();
      } on LocationServiceDisabledException {
        _showMessage(
          'Layanan lokasi tidak aktif. Aktifkan GPS terlebih dahulu.',
        );
        return;
      } on PermissionDeniedException {
        _showMessage('Izin lokasi diperlukan untuk melakukan absensi.');
        return;
      } catch (e) {
        _showMessage(
          'Gagal memperoleh koordinat GPS: $e. Pastikan berada di area '
          'terbuka dengan sinyal GPS yang baik.',
        );
        return;
      }
      if (!mounted) return;

      if (!position.latitude.isFinite ||
          !position.longitude.isFinite ||
          position.latitude < -90 ||
          position.latitude > 90 ||
          position.longitude < -180 ||
          position.longitude > 180) {
        _showMessage('Koordinat GPS tidak valid. Absensi dibatalkan.');
        return;
      }

      setState(() {
        _koordinatAbsenKeduaTeks =
            '${position.latitude.toStringAsFixed(6)}, '
            '${position.longitude.toStringAsFixed(6)}';
        _lokasiTeks = 'Lokasi absen kedua terverifikasi';
      });

      final Uint8List? selfieBytes = await _ambilSelfieUntukAbsen();
      if (!mounted) return;
      if (selfieBytes == null) {
        _showMessage('Pengambilan foto dibatalkan.');
        return;
      }

      final now = DateTime.now();
      final String tanggalLokal =
          "${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}";
      final String waktuLokal =
          "${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}";

      final String selfieDataUrl =
          'data:image/jpeg;base64,${base64Encode(selfieBytes)}';
      final http.Response response = await EmployeeRequest.postJsonWithAuth(
        EmployeeRequest.selfieUri(),
        hr
            ? EmployeeRequest.absenKeduaAdmin(
                userId: userId,
                employeeId: employeeId,
                latitude: position.latitude,
                longitude: position.longitude,
                tanggalLokal: tanggalLokal,
                waktuLokal: waktuLokal,
                accuracy: position.accuracy,
                selfie: selfieDataUrl,
              )
            : EmployeeRequest.absenKedua(
                employeeId: employeeId,
                userId: userId,
                latitude: position.latitude,
                longitude: position.longitude,
                tanggalLokal: tanggalLokal,
                waktuLokal: waktuLokal,
                accuracy: position.accuracy,
                selfie: selfieDataUrl,
              ),
        client: _httpClient,
      );

      if (!mounted) return;
      if (response.statusCode == 401) {
        await _handleUnauthorized();
        return;
      }
      if (response.statusCode == 403) {
        _showMessage(pesanGagalAbsen(response.body, statusCode: response.statusCode));
        return;
      }

      if (response.statusCode == 200 || response.statusCode == 201) {
        await _simpanSelfieLokal('kedua', null, selfieBytes);
        await _simpanWaktuLokal('kedua', now);
        final Map<String, dynamic> data = _mapDataRespons(response.body);
        final String jamKeduaResp = _formatJamDenganDetik(
              data['second_clock_in'] ??
                  data['jam_kedua'] ??
                  data['waktu_kedua'] ??
                  data['time'],
            ) ??
            '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}';
        final String? selfieKeduaUrlResp = _urlSelfieServer(
          data['second_selfie_url'] ??
              data['selfie_second_url'] ??
              data['selfie_kedua_url'] ??
              data['second_selfie'] ??
              data['selfie'],
          data['second_attendance_id'] ??
              data['attendance_id_kedua'] ??
              data['absen_id_kedua'] ??
              data['id'],
          kedua: true,
        );
        if (mounted) {
          setState(() {
            _sudahAbsenKedua = true;
            _jamAbsenKeduaTeks = '$jamKeduaResp WIB';
            _koordinatAbsenKeduaTeks =
                '${position.latitude.toString().trim()}, ${position.longitude.toString().trim()}';
            if (selfieKeduaUrlResp != null && selfieKeduaUrlResp.isNotEmpty) {
              _selfieKeduaUrl = selfieKeduaUrlResp;
            }
          });
        }
        await _cekStatusAbsen();
        if (!mounted) return;
        _showMessage('Absen kedua berhasil dicatat.');
      } else {
        _showMessage(
          pesanGagalAbsen(response.body, statusCode: response.statusCode),
        );
      }
    } catch (e) {
      if (mounted) _showMessage('Terjadi kesalahan: $e');
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Future<void> _handleAbsenPulang() async {
    if (_isProcessing) return;
    setState(() => _isProcessing = true);
    try {
      await AppSession.ensureLoaded();
      final bool gpsEnabled = await Geolocator.isLocationServiceEnabled();
      if (!gpsEnabled) {
        if (mounted) {
          setState(() => _isGpsEnabled = false);
          _showGpsWarning();
        }
        return;
      }
      final String? role = await AppSession.resolveRole();
      final bool hr = AppSession.isHrRole(role);
      final int? employeeId = await AppSession.currentEmployeeId();
      final int? userId = await AppSession.resolveUserId();
      if (userId == null && employeeId == null) {
        if (!mounted) return;
        _showMessage(EmployeeRequest.absenUnavailableMessage(role));
        return;
      }

      final bool hasLocationPermission = await _ensureLocationPermission();
      if (!mounted) return;
      if (!hasLocationPermission) return;

      late final Position position;
      try {
        position = await _ambilPosisiAbsen();
      } on LocationServiceDisabledException {
        _showMessage(
          'Layanan lokasi tidak aktif. Aktifkan GPS terlebih dahulu.',
        );
        return;
      } on PermissionDeniedException {
        _showMessage('Izin lokasi diperlukan untuk melakukan absensi.');
        return;
      } catch (e) {
        _showMessage(
          'Gagal memperoleh koordinat GPS: $e. Pastikan berada di area '
          'terbuka dengan sinyal GPS yang baik.',
        );
        return;
      }
      if (!mounted) return;

      if (!position.latitude.isFinite ||
          !position.longitude.isFinite ||
          position.latitude < -90 ||
          position.latitude > 90 ||
          position.longitude < -180 ||
          position.longitude > 180) {
        _showMessage('Koordinat GPS tidak valid. Absensi dibatalkan.');
        return;
      }

      setState(() {
        _koordinatTeks =
            '${position.latitude.toStringAsFixed(6)}, '
            '${position.longitude.toStringAsFixed(6)}';
        _lokasiTeks = 'Lokasi terverifikasi';
      });
      unawaited(_tandaiLokasiTerdekat(position));

      final Uint8List? selfieBytes = await _ambilSelfieUntukAbsen();
      if (!mounted) return;
      if (selfieBytes == null) {
        _showMessage('Pengambilan foto dibatalkan.');
        return;
      }

      final now = DateTime.now();
      final String tanggalLokal =
          "${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}";
      final String waktuLokal =
          "$tanggalLokal ${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}";

      final String selfieDataUrl =
          'data:image/jpeg;base64,${base64Encode(selfieBytes)}';
      final http.Response response = await EmployeeRequest.postJsonWithAuth(
        Uri.parse(
          '${ApiConfig.baseUrl}/${hr ? 'absen_pulang_admin.php' : 'absen_pulang.php'}',
        ),
        hr
            ? EmployeeRequest.absenPulangAdmin(
                userId: userId,
                employeeId: employeeId,
                latitude: position.latitude,
                longitude: position.longitude,
                tanggalLokal: tanggalLokal,
                waktuLokal: waktuLokal,
                accuracy: position.accuracy,
                selfie: selfieDataUrl,
              )
            : EmployeeRequest.absenPulang(
                employeeId: employeeId,
                userId: userId,
                latitude: position.latitude,
                longitude: position.longitude,
                tanggalLokal: tanggalLokal,
                waktuLokal: waktuLokal,
                accuracy: position.accuracy,
                selfie: selfieDataUrl,
              ),
        client: _httpClient,
      );

      if (!mounted) return;
      if (response.statusCode == 401) {
        await _handleUnauthorized();
        return;
      }
      if (response.statusCode == 403) {
        _showMessage(
          pesanGagalAbsen(response.body, statusCode: response.statusCode),
        );
        return;
      }

      if (response.statusCode == 200) {
        await _simpanSelfieLokal('pulang', null, selfieBytes);
        await _simpanWaktuLokal('pulang', now);
        _terapkanWaktuPulangDariRespons(response.body);
        await _cekStatusAbsen();
        if (!mounted) return;

        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => AbsenSuccessScreen(
              photoPath: _selfiePulangPath,
              photoBytes: selfieBytes,
              latitude: position.latitude,
              longitude: position.longitude,
              takenAt: now,
              jamMasuk: _jamPulangTeks,
              isPulang: true,
              jamSelesaiKerja: _jamKeluarKerja,
              statusPulang: _statusPulangApi,
            ),
          ),
        );
      } else {
        _showMessage(
          pesanGagalAbsen(response.body, statusCode: response.statusCode),
        );
      }
    } catch (e) {
      if (mounted) _showMessage('Terjadi kesalahan: $e');
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Future<void> _handleUnauthorized() async {
    if (mounted) setState(() => _isProcessing = false);
    await AppSession.handleSessionExpired(
      message: 'Sesi login berakhir, silakan masuk kembali',
    );
  }

  Future<bool> _ensureLocationPermission() async {
    LocationPermission permission = await _timeoutLokasi(
      Geolocator.checkPermission(),
      const Duration(seconds: 6),
    );
    if (permission == LocationPermission.denied) {
      permission = await _timeoutLokasi(
        Geolocator.requestPermission(),
        const Duration(seconds: 6),
      );
    }
    if (!mounted) return false;
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      if (kIsWeb) {
        setState(() {
          _lokasiPerluIzin = true;
          _lokasiTeks = 'Izin lokasi situs diblokir browser';
          _koordinatTeks = '';
        });
        _tampilkanPanduanIzinLokasiWeb();
      } else {
        _showMessage(
          permission == LocationPermission.deniedForever
              ? 'Izin lokasi ditolak permanen. Aktifkan lewat pengaturan aplikasi/browser.'
              : 'Izin lokasi diperlukan untuk melakukan absensi.',
          actionLabel:
              (!kIsWeb && permission == LocationPermission.deniedForever)
                  ? 'Buka pengaturan'
                  : null,
          onAction: (!kIsWeb && permission == LocationPermission.deniedForever)
              ? () => Geolocator.openAppSettings()
              : null,
        );
      }
      return false;
    }
    final bool serviceEnabled = await _timeoutLokasi(
      Geolocator.isLocationServiceEnabled(),
      const Duration(seconds: 6),
    );
    if (!mounted) return false;
    if (!serviceEnabled) {
      if (kIsWeb) {
        _showMessage('Layanan lokasi tidak aktif. Aktifkan lokasi di perangkat/browser Anda.');
      } else {
        _showMessage(
          'Layanan lokasi tidak aktif. Aktifkan GPS terlebih dahulu.',
          actionLabel: kIsWeb ? null : 'Aktifkan',
          onAction: kIsWeb ? null : () => Geolocator.openLocationSettings(),
        );
      }
      return false;
    }
    return true;
  }

  void _showMessage(
    String message, {
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    final AppToastType type = AppToast.typeFromMessage(message);
    AppToast.show(
      message,
      type: type,
      action: actionLabel == null || onAction == null
          ? null
          : AppToastAction(label: actionLabel, onPressed: onAction),
    );
  }

  Widget _buildAksiCepat() {
    final List<({IconData icon, String label, Widget halaman})> aksi =
        <({IconData icon, String label, Widget halaman})>[
      (
        icon: Icons.event_available_rounded,
        label: 'Cuti/Izin',
        halaman: const LayananCutiScreen(),
      ),
      (
        icon: Icons.support_agent_rounded,
        label: 'Tiket HR',
        halaman: HrTicketScreen(isHrMode: AppSession.isHr),
      ),
      (
        icon: Icons.person_off_outlined,
        label: 'Resign',
        halaman: const ResignRequestScreen(),
      ),
      (
        icon: Icons.medical_services_outlined,
        label: 'Medical',
        halaman: const MedicalClaimScreen(),
      ),
      (
        icon: Icons.receipt_long_outlined,
        label: 'Pay Slip',
        halaman: const PaySlipScreen(),
      ),
      (
        icon: Icons.bar_chart_rounded,
        label: 'Kinerja',
        halaman: const PerformanceManagementScreen(),
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const Text(
          'Pengajuan Cepat',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final int kolom = constraints.maxWidth >= 520
                ? 6
                : (constraints.maxWidth >= 360 ? 3 : 2);
            final double lebar =
                (constraints.maxWidth - (kolom - 1) * 10) / kolom;
            return Wrap(
              spacing: 10,
              runSpacing: 10,
              children: <Widget>[
                for (final ({IconData icon, String label, Widget halaman}) a
                    in aksi)
                  SizedBox(
                    width: lebar,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => Navigator.of(context).push<void>(
                        MaterialPageRoute<void>(builder: (_) => a.halaman),
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          children: <Widget>[
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color:
                                    AppColors.primary.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(11),
                              ),
                              child: Icon(
                                a.icon,
                                size: 19,
                                color: AppColors.primary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              a.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildJamKerjaHeader() {
    return Row(
      children: <Widget>[
        const _IconBox(icon: Icons.schedule_rounded),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text(
                'Jam kerja hari ini',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  '$_jamMasukKerja - $_jamKeluarKerja',
                  maxLines: 1,
                  softWrap: false,
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final StatusAbsenKind statusMasuk = AbsenStatus.statusMasuk(
      jamMasuk: _sudahAbsenMasuk ? _jamAbsenTeks : null,
      jamMulaiKerja: _jamMasukKerja,
    );
    final StatusAbsenKind statusPulang = AbsenStatus.statusPulang(
      jamPulang: _sudahAbsenPulang ? _jamPulangTeks : null,
      jamSelesaiKerja: _jamKeluarKerja,
      statusEksplisit: _statusPulangApi,
    );

    return Scaffold(
      appBar: GlassAppBar(
        title: const Text('Absen'),
        subtitle: Text(_tanggalHariIni()),
        showBackButton: false,
      ),
      body: SafeArea(
        top: false,
        child: AppRefreshIndicator(
          onRefresh: () async {
            await _muatPathSelfieLokal();
            await Future.wait(<Future<void>>[
              _fetchJamKerja(),
              _cekStatusAbsen(),
            ]);
          },
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 116),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DashboardWelcome(
                  usernameLoader: AppSession.resolveUsername,
                ),
                const SizedBox(height: 12),
                if (_isClockOutOverdue) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    margin: const EdgeInsets.only(bottom: 10),
                    decoration: BoxDecoration(
                      color: Colors.red.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.red.withValues(alpha: 0.30)),
                    ),
                    child: Text(
                      'Sudah lewat jam pulang ($_jamKeluarKerja), jangan lupa lakukan Absen Keluar',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: Colors.red.shade700,
                      ),
                    ),
                  ),
                ],
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      _buildJamKerjaHeader(),
                      const SizedBox(height: 10),
                      SelfiePreviewCard(
                  sudahMasuk: _sudahAbsenMasuk,
                  sudahPulang: _sudahAbsenPulang,
                  sudahKedua: _sudahAbsenKedua,
                  jamMasuk: _jamAbsenTeks,
                  jamPulang: _jamPulangTeks,
                  jamKedua: _jamAbsenKeduaTeks,
                  lokalMasuk: _selfieMasukPath,
                  lokalPulang: _selfiePulangPath,
                  lokalKedua: _selfieKeduaPath,
                  bytesMasuk: _selfieMasukBytes,
                  bytesPulang: _selfiePulangBytes,
                  bytesKedua: _selfieKeduaBytes,
                  urlMasuk: _selfieMasukUrl,
                  urlPulang: _selfiePulangUrl,
                  urlKedua: _selfieKeduaUrl,
                  headers: ApiConfig.authHeaders(_token),
                  koordinat: (_sudahAbsenKedua && _koordinatAbsenKeduaTeks.isNotEmpty)
                      ? _koordinatAbsenKeduaTeks
                      : (_koordinatAbsenTeks.isEmpty
                          ? _koordinatTeks
                          : _koordinatAbsenTeks),
                ),
                const SizedBox(height: 12),
                if (!_sudahAbsenMasuk) ...[
                  PrimaryButton(
                    label: _isProcessing
                        ? 'Memproses...'
                        : 'Ambil Foto & Absen Masuk',
                    icon: Icons.camera_front_rounded,
                    isLoading: _isProcessing,
                    onPressed: _isProcessing ? null : _handleAbsenMasuk,
                  ),
                ] else if (!_sudahAbsenPulang) ...[
                  if (_sudahAbsenKedua)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 14,
                      ),
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: AppColors.success.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppColors.success.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Text(
                        'Absen Telah Tercatat ($_jamAbsenKeduaTeks)',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.success,
                        ),
                      ),
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: PrimaryButton(
                        label: _isProcessing
                            ? 'Memproses...'
                            : 'Absen Kedua',
                        icon: Icons.camera_enhance_rounded,
                        isLoading: _isProcessing,
                        onPressed: _isProcessing ? null : _handleAbsenKedua,
                      ),
                    ),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _isProcessing ? null : _handleAbsenPulang,
                      icon: const Icon(Icons.logout_rounded),
                      label: const Text('Absen Keluar'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primary,
                        side: const BorderSide(
                          color: AppColors.primary,
                          width: 2,
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ] else ...[
                  const Center(
                    child: Text(
                      'Anda sudah menyelesaikan absen hari ini',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.green,
                      ),
                    ),
                  ),
                ],
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      size: 15,
                      color: AppColors.textSecondary,
                    ),
                    SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Pastikan kamu berada di area kantor dan izinkan akses kamera serta lokasi saat melakukan absensi.',
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.4,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                const BirthdayCard(),
                const SizedBox(height: 14),
                _buildAksiCepat(),
                const SizedBox(height: 14),

                SectionCard(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const _IconBox(icon: Icons.location_on_outlined),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'LOKASI TERDETEKSI',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.7,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  _isGpsEnabled
                                      ? _lokasiTeks
                                      : 'Lokasi GPS dimatikan',
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    height: 1.35,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox.shrink(),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (_lokasiPerluIzin || !_isGpsEnabled)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.red.shade50,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                _lokasiPerluIzin ? 'Izin lokasi' : 'GPS nonaktif',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.red.shade700,
                                ),
                              ),
                            )
                          else
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const StatusBadge(
                                  label: 'GPS aktif',
                                  color: AppColors.success,
                                ),
                                IconButton(
                                  tooltip: 'Perbarui Lokasi',
                                  onPressed: _memintaIzinLokasi
                                      ? null
                                      : () => _dapatkanLokasi(dariTombol: true),
                                  icon: _memintaIzinLokasi
                                      ? const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const Icon(Icons.refresh_rounded),
                                ),
                              ],
                            ),
                        ],
                      ),
                      if (_lokasiPerluIzin || !_isGpsEnabled) ...[
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: _memintaIzinLokasi
                                ? null
                                : () => _dapatkanLokasi(dariTombol: true),
                            icon: _memintaIzinLokasi
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.my_location),
                            label: Text(
                              _memintaIzinLokasi
                                  ? 'Meminta izin lokasi...'
                                  : 'Izinkan & Aktifkan Lokasi',
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                SectionCard(
                  padding: const EdgeInsets.all(18),
                  child: Row(
                    children: [
                      const _IconBox(icon: Icons.access_time_filled_rounded),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Waktu masuk hari ini',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 3),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.center,
                              child: Text(
                                _jamAbsenTeks == '--:--'
                                    ? 'Belum melakukan absen'
                                    : _jamAbsenTeks,
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                softWrap: false,
                                style: TextStyle(
                                  fontSize: _jamAbsenTeks == '--:--' ? 14 : 18,
                                  fontWeight: FontWeight.w800,
                                  color: _jamAbsenTeks == '--:--'
                                      ? AppColors.textSecondary
                                      : AppColors.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (statusMasuk != StatusAbsenKind.tidakAda) ...[
                        const SizedBox(width: 8),
                        StatusBadge(
                          label: statusMasuk.label,
                          color: statusMasuk.color,
                        ),
                      ],
                    ],
                  ),
                ),
                if (_sudahAbsenKedua) ...[
                  const SizedBox(height: 14),
                  SectionCard(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const _IconBox(icon: Icons.camera_alt_rounded),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Absen Kedua',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    _jamAbsenKeduaTeks,
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const StatusBadge(
                              label: 'Tercatat',
                              color: AppColors.success,
                            ),
                          ],
                        ),
                        const SizedBox.shrink(),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 14),

                SectionCard(
                  padding: const EdgeInsets.all(18),
                  child: Row(
                    children: [
                      const _IconBox(icon: Icons.logout_rounded),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Waktu keluar hari ini',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 3),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.center,
                              child: Text(
                                _jamPulangTeks == '--:--'
                                    ? 'Belum melakukan absen pulang'
                                    : _jamPulangTeks,
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                softWrap: false,
                                style: TextStyle(
                                  fontSize: _jamPulangTeks == '--:--' ? 14 : 18,
                                  fontWeight: FontWeight.w800,
                                  color: _jamPulangTeks == '--:--'
                                      ? AppColors.textSecondary
                                      : AppColors.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (statusPulang != StatusAbsenKind.tidakAda) ...[
                        const SizedBox(width: 8),
                        StatusBadge(
                          label: statusPulang.label,
                          color: statusPulang.color,
                        ),
                      ],
                    ],
                  ),
                ),
                if (_sudahAbsenPulang) ...<Widget>[
                  const SizedBox(height: 14),
                  SectionCard(
                    padding: const EdgeInsets.all(18),
                    child: Row(
                      children: <Widget>[
                        const _IconBox(icon: Icons.timer_outlined),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              const Text(
                                'Waktu Kerja Hari Ini',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 3),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.center,
                                child: Text(
                                  'Waktu Kerja: $_waktuKerjaTeks',
                                  textAlign: TextAlign.center,
                                  maxLines: 1,
                                  softWrap: false,
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _IconBox extends StatelessWidget {
  const _IconBox({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Icon(icon, size: 21, color: AppColors.primary),
    );
  }
}

