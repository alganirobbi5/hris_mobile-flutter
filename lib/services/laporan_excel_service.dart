import 'dart:convert';
import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:http/http.dart' as http;

import 'laporan_excel_save_stub.dart'
    if (dart.library.io) 'laporan_excel_save_io.dart'
    if (dart.library.html) 'laporan_excel_save_web.dart' as saver;

import '../config/api_config.dart';
import '../services/app_session.dart';
import '../services/laporan_absensi_admin_service.dart';

class LaporanExcelException implements Exception {
  const LaporanExcelException(this.message);

  final String message;

  @override
  String toString() => message;
}

class LaporanAbsensiRow {
  const LaporanAbsensiRow({
    required this.id,
    required this.tanggal,
    required this.jamMasuk,
    required this.jamKeluar,
    required this.nama,
    this.fotoUrl = '',
    this.selfieInUrl = '',
    this.selfieOutUrl = '',
    this.jabatan = '',
    this.totalWork = '',
    this.recordType = '',
    this.alamat = '',
    this.latitude = '',
    this.longitude = '',
    this.terlambatDariServer,
    this.jamMasukKerja = '',
    this.status = '',
    this.hasSecondClockIn = false,
    this.jamKedua = '',
    this.secondSelfieUrl = '',
    this.secondLatitude = '',
    this.secondLongitude = '',
    this.secondLocationName = '',
  });

  factory LaporanAbsensiRow.fromJson(Map<String, dynamic> json) {
    final String firstName = (json['first_name'] ?? '').toString().trim();
    final String lastName = (json['last_name'] ?? '').toString().trim();
    final String namaLengkap = '$firstName $lastName'.trim();
    final String nama = (json['nama'] ??
            json['nama_lengkap'] ??
            json['nama_karyawan'] ??
            json['employee_name'] ??
            json['name'] ??
            namaLengkap)
        .toString()
        .trim();

    return LaporanAbsensiRow(
      id: int.tryParse(
            (json['id'] ?? json['absen_id'] ?? json['attendance_id'] ?? '')
                .toString(),
          ) ??
          0,
      tanggal: (json['date'] ??
              json['tanggal'] ??
              json['tanggal_lokal'] ??
              json['created_at'] ??
              '')
          .toString(),
      jamMasuk: (json['clock_in'] ?? json['jam_masuk'] ?? json['masuk'] ?? '')
          .toString(),
      jamKeluar: (json['clock_out'] ??
              json['jam_keluar'] ??
              json['jam_pulang'] ??
              json['pulang'] ??
              '')
          .toString(),
      nama: nama.isEmpty ? 'Tanpa Nama' : nama,
      // Field opsional: otomatis dipakai kalau backend mulai mengirimnya.
      fotoUrl: (json['foto_url'] ??
              json['foto'] ??
              json['selfie'] ??
              json['selfie_in_url'] ??
              '')
          .toString(),
      selfieInUrl: (json['selfie_in_url'] ?? '').toString(),
      selfieOutUrl: (json['selfie_out_url'] ?? '').toString(),
      jabatan: (json['jabatan'] ??
              json['designation_name'] ??
              json['position'] ??
              '')
          .toString(),
      totalWork: (json['total_work'] ?? json['total_jam_kerja'] ?? '').toString(),
      recordType: (json['record_type'] ?? 'employee').toString(),
      alamat: (json['alamat'] ?? '').toString(),
      latitude: (json['latitude'] ?? '').toString(),
      longitude: (json['longitude'] ?? '').toString(),
      terlambatDariServer: json['terlambat'] is bool
          ? json['terlambat'] as bool
          : (json['terlambat']?.toString().toLowerCase() == 'true'
              ? true
              : (json['terlambat']?.toString().toLowerCase() == 'false'
                  ? false
                  : null)),
      jamMasukKerja: (json['jam_masuk_kerja'] ?? '').toString(),
      status: (json['status'] ??
              json['kehadiran'] ??
              json['keterangan'] ??
              '')
          .toString(),
      hasSecondClockIn: json['has_second_clock_in'] == true ||
          json['has_second_clock_in']?.toString() == '1' ||
          (json['second_clock_in'] ?? '').toString().trim().isNotEmpty,
      jamKedua: (json['second_clock_in'] ??
              json['jam_kedua'] ??
              json['clock_in_2'] ??
              '')
          .toString(),
      secondSelfieUrl: (json['second_selfie_url'] ??
              json['selfie_second_url'] ??
              json['selfie_kedua_url'] ??
              json['second_selfie'] ??
              '')
          .toString(),
      secondLatitude: (json['second_latitude'] ??
              json['latitude_kedua'] ??
              json['lat_kedua'] ??
              '')
          .toString(),
      secondLongitude: (json['second_longitude'] ??
              json['longitude_kedua'] ??
              json['lng_kedua'] ??
              json['lon_kedua'] ??
              '')
          .toString(),
      secondLocationName: (json['second_location_name'] ??
              json['lokasi_kedua'] ??
              json['second_location'] ??
              '')
          .toString(),
    );
  }

  final int id;
  final String tanggal;
  final String jamMasuk;
  final String jamKeluar;
  final String nama;
  final String fotoUrl;
  final String selfieInUrl;
  final String selfieOutUrl;
  final String jabatan;
  final String totalWork;
  final String recordType;
  final String alamat;
  final String latitude;
  final String longitude;
  final bool? terlambatDariServer;
  final String jamMasukKerja;
  final String status;
  final bool hasSecondClockIn;
  final String jamKedua;
  final String secondSelfieUrl;
  final String secondLatitude;
  final String secondLongitude;
  final String secondLocationName;

  DateTime? get tanggalDate => DateTime.tryParse(tanggal);

  String get hari {
    final DateTime? date = tanggalDate;
    if (date == null) return '-';
    const List<String> namaHari = <String>[
      'Senin',
      'Selasa',
      'Rabu',
      'Kamis',
      'Jumat',
      'Sabtu',
      'Minggu',
    ];
    return namaHari[date.weekday - 1];
  }

  String get tanggalTampil {
    final DateTime? date = tanggalDate;
    if (date == null) return tanggal.isEmpty ? '-' : tanggal;
    return '${_duaDigit(date.day)}/${_duaDigit(date.month)}/${date.year}';
  }

  String get jamMasukTampil => _jam(jamMasuk);

  String get jamKeluarTampil => _jam(jamKeluar);

  String get jamKeduaTampil => extractClockTime(jamKedua);

  String get koordinatKeduaTampil {
    final String lat = secondLatitude.trim();
    final String lng = secondLongitude.trim();
    if (lat.isEmpty || lng.isEmpty) return '-';
    return '$lat, $lng';
  }

  bool get terlambat {
    final String masuk = jamMasuk.trim();
    if (masuk.isEmpty || masuk.startsWith('00:00:00')) return false;
    if (terlambatDariServer != null) return terlambatDariServer!;
    final String batas = jamMasukKerja.trim().isEmpty
        ? '08:00:00'
        : jamMasukKerja.trim();
    final DateTime? masukDate = _parseJamKeHariIni(masuk);
    final DateTime? batasDate = _parseJamKeHariIni(batas);
    if (masukDate != null && batasDate != null) {
      return masukDate.isAfter(batasDate);
    }
    return masuk.compareTo(batas) > 0;
  }

  static DateTime? _parseJamKeHariIni(String raw) {
    final String jam = extractClockTime(raw);
    if (jam == '-' || !jam.contains(':')) return null;
    final List<String> parts = jam.split(':');
    if (parts.length < 2) return null;
    final int? h = int.tryParse(parts[0]);
    final int? m = int.tryParse(parts[1]);
    if (h == null || m == null) return null;
    final DateTime now = DateTime.now();
    return DateTime(now.year, now.month, now.day, h, m);
  }

  String get statusTampil {
    final String statusNormal = status.trim().toLowerCase();
    if (statusNormal == 'libur' || statusNormal == 'holiday') return 'Libur';
    final String masuk = jamMasuk.trim();
    if (masuk.isEmpty || masuk.startsWith('00:00:00')) return '-';
    return terlambat ? 'Terlambat' : 'Tepat Waktu';
  }

  bool get isLibur => statusTampil == 'Libur';

  String get koordinatTampil {
    final String lat = latitude.trim();
    final String lng = longitude.trim();
    if (lat.isEmpty || lng.isEmpty) return '-';
    return '$lat, $lng';
  }

  String get alamatTampil {
    final String value = alamat.trim();
    return value.isEmpty ? '-' : value;
  }

  String get fotoTampil => fotoUrl.trim().isEmpty ? '-' : 'Lihat Foto';

  static String _jam(String raw) => extractClockTime(raw);

  static String extractClockTime(dynamic raw) {
    if (raw == null) return '-';
    final String value = raw.toString().trim();
    if (value.isEmpty || value == '-' || value.toLowerCase() == 'null') {
      return '-';
    }
    if (value.startsWith('00:00:00')) return '-';
    final DateTime? parsed = DateTime.tryParse(value);
    if (parsed != null) {
      final String hh = parsed.hour.toString().padLeft(2, '0');
      final String mm = parsed.minute.toString().padLeft(2, '0');
      return '$hh:$mm';
    }
    final RegExpMatch? match =
        RegExp(r'(\d{1,2}):(\d{2})(?::\d{2})?').firstMatch(value);
    if (match != null) {
      final String hh = match.group(1)!.padLeft(2, '0');
      final String mm = match.group(2)!;
      return '$hh:$mm';
    }
    return value.length >= 5 ? value.substring(0, 5) : value;
  }

  static String _duaDigit(int value) => value.toString().padLeft(2, '0');
}

class LaporanExcelService {
  LaporanExcelService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const String _endpoint = 'laporan_absensi.php';
  static const String _companyName = 'PT Contoh Maju Sejahtera';
  static const String _sheetName = 'Laporan Absensi';
  static const String _excelMime =
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';

  Future<List<LaporanAbsensiRow>> fetchRows({
    String? tanggal,
    String? startDate,
    String? endDate,
  }) async {
    final String? token = await AppSession.resolveToken();

    final Uri url = ApiConfig.uri(_endpoint);
    final Map<String, String> query = <String, String>{};
    if (startDate != null &&
        startDate.isNotEmpty &&
        endDate != null &&
        endDate.isNotEmpty) {
      query['start_date'] = startDate;
      query['end_date'] = endDate;
    } else if (tanggal != null && tanggal.isNotEmpty) {
      query['date'] = tanggal;
    }
    final Uri target = query.isEmpty
        ? url
        : url.replace(queryParameters: query);

    final http.Response response;
    try {
      response = await _client
          .get(target, headers: ApiConfig.authHeaders(token))
          .timeout(const Duration(seconds: 30));
    } catch (_) {
      throw const LaporanExcelException(
        'Gagal terhubung ke server. Periksa koneksi internet.',
      );
    }

    if (response.statusCode == 401) {
      await AppSession.handleSessionExpired();
      throw const LaporanExcelException(
        'Session invalid atau tidak memiliki izin HR. Silakan login kembali.',
      );
    }

    if (response.statusCode == 403) {
      throw LaporanExcelException(
        'Akses ditolak. Anda tidak memiliki izin HR untuk melihat laporan absensi.',
      );
    }

    if (response.statusCode != 200) {
      throw LaporanExcelException(
        'Server mengembalikan kode ${response.statusCode}.',
      );
    }

    final dynamic decoded;
    try {
      decoded = jsonDecode(response.body);
    } on FormatException {
      throw const LaporanExcelException('Format data laporan tidak valid.');
    }

    final List<dynamic> data = _extractRows(decoded);
    return data
        .whereType<Map<String, dynamic>>()
        .map(LaporanAbsensiRow.fromJson)
        .where((LaporanAbsensiRow row) => !row.isLibur)
        .toList();
  }

  static List<dynamic> _extractRows(dynamic decoded) {
    List<dynamic> hasil = const <dynamic>[];
    if (decoded is List) {
      hasil = decoded;
    } else if (decoded is Map<String, dynamic>) {
      for (final String key in <String>['data', 'absensi', 'result', 'list']) {
        final dynamic value = decoded[key];
        if (value is List) {
          hasil = value;
          break;
        }
      }
    }
    return hasil.where((dynamic item) {
      if (item is! Map<String, dynamic>) return false;
      if ((item['record_type'] ?? '').toString().toLowerCase() == 'holiday') {
        return false;
      }
      final String nama =
          (item['nama'] ?? item['employee_name'] ?? '').toString().trim();
      return nama != 'Hari Libur';
    }).toList();
  }

  /// Samakan berbagai format tanggal dari backend menjadi `yyyy-MM-dd`
  /// supaya filter tanggal bekerja terlepas dari bentuk field `date`.
  static String tanggalNormal(String value) {
    final String text = value.trim();
    if (text.isEmpty) return '';

    final DateTime? parsed = DateTime.tryParse(text);
    if (parsed != null) return _formatTanggal(parsed);

    final RegExpMatch? iso = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(text);
    if (iso != null) {
      return '${iso.group(1)}-${iso.group(2)}-${iso.group(3)}';
    }

    final RegExpMatch? lokal =
        RegExp(r'^(\d{1,2})/(\d{1,2})/(\d{4})$').firstMatch(text);
    if (lokal != null) {
      return '${lokal.group(3)}-'
          '${lokal.group(2)!.padLeft(2, '0')}-'
          '${lokal.group(1)!.padLeft(2, '0')}';
    }
    return text;
  }

  static String _formatTanggal(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';

  /// Tanggal hari ini mengikuti timezone perusahaan (Asia/Jakarta),
  /// sama seperti Config::companyToday() di backend.
  static String tanggalHariIni() =>
      _formatTanggal(DateTime.now().toUtc().add(const Duration(hours: 7)));

  /// Ambil absensi hari ini langsung dari database (filter server-side).
  /// Fallback filter client-side tetap ada agar tetap benar jika server
  /// belum menerima parameter ?date=.
  Future<List<LaporanAbsensiRow>> fetchHariIni() async {
    final String hariIni = tanggalHariIni();
    final List<LaporanAbsensiRow> semua = await fetchRows(tanggal: hariIni);
    return semua
        .where(
          (LaporanAbsensiRow row) => tanggalNormal(row.tanggal) == hariIni,
        )
        .toList();
  }

  /// Membuat file Excel lalu membuka share sheet agar user bisa
  /// menyimpan/mengirim file ke perangkat lain.
  Future<void> exportAndShare({
    String? startDate,
    String? endDate,
    String? periodeLabel,
    String? namaPerusahaan,
  }) async {
    List<LaporanAbsensiRow> rows = await fetchRows(
      startDate: startDate,
      endDate: endDate,
    );
    try {
      final List<LaporanAbsensiRow> adminRows =
          await LaporanAbsensiAdminService.fetchRentang(
        startDate: startDate,
        endDate: endDate,
      );
      final Set<String> kunci = rows
          .map(
            (LaporanAbsensiRow row) => row.id > 0
                ? 'id:${row.id}'
                : '${row.tanggal}|${row.nama}|${row.jamMasuk}',
          )
          .toSet();
      for (final LaporanAbsensiRow row in adminRows) {
        final String rowKey = row.id > 0
            ? 'id:${row.id}'
            : '${row.tanggal}|${row.nama}|${row.jamMasuk}';
        if (kunci.add(rowKey)) rows.add(row);
      }
    } on LaporanAbsensiAdminException catch (_) {
      // Laporan admin belum tersedia di server; ekspor tetap berjalan.
    } catch (_) {
      // Laporan admin gagal; ekspor tetap berjalan.
    }
    if (startDate != null &&
        startDate.isNotEmpty &&
        endDate != null &&
        endDate.isNotEmpty) {
      rows = rows.where((LaporanAbsensiRow row) {
        final String tanggal = tanggalNormal(row.tanggal);
        if (tanggal.isEmpty) return false;
        return tanggal.compareTo(startDate) >= 0 &&
            tanggal.compareTo(endDate) <= 0;
      }).toList();
    }
    if (rows.isEmpty) {
      throw const LaporanExcelException('Belum ada data absensi untuk diekspor.');
    }

    final List<int> bytes = buildWorkbookBytes(
      rows,
      periodeLabel: periodeLabel,
      namaPerusahaan: namaPerusahaan,
    );

    final String tanggalFile = (startDate != null && endDate != null)
        ? '${startDate.replaceAll('-', '')}_sampai_${endDate.replaceAll('-', '')}'
        : _tanggalFile(DateTime.now());
    final String fileName = 'Laporan_Absensi_$tanggalFile.xlsx';
    await saver.saveAndShareExcel(
      Uint8List.fromList(bytes),
      fileName: fileName,
      mimeType: _excelMime,
      subject: 'Laporan Absensi ${periodeLabel ?? tanggalFile}',
      text: 'Laporan absensi ${periodeLabel ?? tanggalFile}',
    );
  }

  List<int> buildWorkbookBytes(
    List<LaporanAbsensiRow> rows, {
    String? periodeLabel,
    String? namaPerusahaan,
  }) {
    final Excel excel = Excel.createExcel();
    final Sheet sheet = excel[_sheetName];
    excel.setDefaultSheet(_sheetName);
    if (excel.sheets.containsKey('Sheet1')) {
      excel.delete('Sheet1');
    }

    _setColumnWidths(sheet);

    // Palet warna.
    final ExcelColor headerBg = ExcelColor.fromHexString('FF5B4CFF');
    final ExcelColor titleBg = ExcelColor.fromHexString('FF4436D6');
    final ExcelColor softBg = ExcelColor.fromHexString('FFEEF0FF');
    final ExcelColor zebraBg = ExcelColor.fromHexString('FFF6F7FB');
    final ExcelColor borderColor = ExcelColor.fromHexString('FFD1D5DB');
    final ExcelColor textDark = ExcelColor.fromHexString('FF1B1B2F');
    final ExcelColor textMuted = ExcelColor.fromHexString('FF7A7A9D');
    final ExcelColor greenText = ExcelColor.fromHexString('FF1BA97F');
    final ExcelColor greenBg = ExcelColor.fromHexString('FFE6F7F1');
    final ExcelColor redText = ExcelColor.fromHexString('FFE5484D');
    final ExcelColor redBg = ExcelColor.fromHexString('FFFDECEC');

    final Border border = Border(
      borderStyle: BorderStyle.Thin,
      borderColorHex: borderColor,
    );

    // Layout baris.
    const int titleRow = 0;
    const int companyRow = 1;
    const int periodRow = 2;
    const int printedRow = 3;
    const int spacerRow = 4;
    const int headerRow = 5;
    final int dataStartRow = headerRow + 1;
    final int dataEndRow = dataStartRow + rows.length - 1;

    final DateTime now = DateTime.now();
    final String period = (periodeLabel != null && periodeLabel.isNotEmpty)
        ? periodeLabel
        : _periode(rows);

    // Judul.
    sheet.merge(
      CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: titleRow),
      CellIndex.indexByColumnRow(columnIndex: 7, rowIndex: titleRow),
      customValue: TextCellValue('LAPORAN ABSENSI KARYAWAN'),
    );
    _styleRange(
      sheet,
      CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: titleRow),
      CellIndex.indexByColumnRow(columnIndex: 7, rowIndex: titleRow),
      CellStyle(
        bold: true,
        fontSize: 18,
        fontColorHex: ExcelColor.white,
        backgroundColorHex: titleBg,
        horizontalAlign: HorizontalAlign.Center,
        verticalAlign: VerticalAlign.Center,
      ),
    );

    sheet.merge(
      CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: companyRow),
      CellIndex.indexByColumnRow(columnIndex: 7, rowIndex: companyRow),
        customValue: TextCellValue(
          (namaPerusahaan != null && namaPerusahaan.trim().isNotEmpty
                  ? namaPerusahaan
                  : _companyName)
              .toUpperCase(),
        ),
    );
    _styleRange(
      sheet,
      CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: companyRow),
      CellIndex.indexByColumnRow(columnIndex: 7, rowIndex: companyRow),
      CellStyle(
        bold: true,
        fontSize: 12,
        fontColorHex: textDark,
        backgroundColorHex: softBg,
        horizontalAlign: HorizontalAlign.Center,
        verticalAlign: VerticalAlign.Center,
      ),
    );

    sheet.merge(
      CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: periodRow),
      CellIndex.indexByColumnRow(columnIndex: 7, rowIndex: periodRow),
      customValue: TextCellValue('Periode: $period'),
    );
    _styleRange(
      sheet,
      CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: periodRow),
      CellIndex.indexByColumnRow(columnIndex: 7, rowIndex: periodRow),
      CellStyle(
        fontSize: 10,
        fontColorHex: textMuted,
        backgroundColorHex: softBg,
        horizontalAlign: HorizontalAlign.Center,
        verticalAlign: VerticalAlign.Center,
      ),
    );

    sheet.merge(
      CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: printedRow),
      CellIndex.indexByColumnRow(columnIndex: 7, rowIndex: printedRow),
      customValue: TextCellValue(
        'Dicetak: ${_duaDigit(now.day)}/${_duaDigit(now.month)}/${now.year} '
        '${_duaDigit(now.hour)}:${_duaDigit(now.minute)} WIB',
      ),
    );
    _styleRange(
      sheet,
      CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: printedRow),
      CellIndex.indexByColumnRow(columnIndex: 7, rowIndex: printedRow),
      CellStyle(
        fontSize: 9,
        fontColorHex: textMuted,
        backgroundColorHex: softBg,
        horizontalAlign: HorizontalAlign.Right,
        verticalAlign: VerticalAlign.Center,
      ),
    );

    sheet.setRowHeight(titleRow, 36);
    sheet.setRowHeight(companyRow, 24);
    sheet.setRowHeight(periodRow, 20);
    sheet.setRowHeight(printedRow, 20);
    sheet.setRowHeight(spacerRow, 8);
    sheet.setRowHeight(headerRow, 30);

    // Header tabel.
    const List<String> headers = <String>[
      'No',
      'Tanggal',
      'Hari',
      'Nama Karyawan',
      'Jam Masuk',
      'Jam Keluar',
      'Status',
      'Koordinat',
    ];
    final CellStyle headerStyle = CellStyle(
      bold: true,
      fontSize: 11,
      fontColorHex: ExcelColor.white,
      backgroundColorHex: headerBg,
      horizontalAlign: HorizontalAlign.Center,
      verticalAlign: VerticalAlign.Center,
      textWrapping: TextWrapping.WrapText,
      leftBorder: border,
      rightBorder: border,
      topBorder: border,
      bottomBorder: border,
    );

    for (int col = 0; col < headers.length; col++) {
      _setCell(
        sheet,
        row: headerRow,
        column: col,
        value: TextCellValue(headers[col]),
        style: headerStyle,
      );
    }

    final CellStyle baseStyle = CellStyle(
      fontSize: 10,
      fontColorHex: textDark,
      verticalAlign: VerticalAlign.Center,
      leftBorder: border,
      rightBorder: border,
      topBorder: border,
      bottomBorder: border,
    );
    final CellStyle centeredStyle = baseStyle.copyWith(
      horizontalAlignVal: HorizontalAlign.Center,
      verticalAlignVal: VerticalAlign.Center,
    );
    final CellStyle leftStyle = baseStyle.copyWith(
      horizontalAlignVal: HorizontalAlign.Left,
      textWrappingVal: TextWrapping.WrapText,
    );

    int tepatWaktu = 0;
    int terlambat = 0;

    for (int i = 0; i < rows.length; i++) {
      final LaporanAbsensiRow row = rows[i];
      final int excelRow = dataStartRow + i;
      final bool zebra = i.isOdd;
      final ExcelColor? rowBg = zebra ? zebraBg : null;

      if (row.statusTampil == 'Terlambat') {
        terlambat++;
      } else if (row.statusTampil == 'Tepat Waktu') {
        tepatWaktu++;
      }

      CellStyle rowStyle(CellStyle style) {
        return rowBg == null
            ? style
            : style.copyWith(backgroundColorHexVal: rowBg);
      }

      sheet.setRowHeight(excelRow, 22);

      _setCell(
        sheet,
        row: excelRow,
        column: 0,
        value: IntCellValue(i + 1),
        style: rowStyle(centeredStyle),
      );
      _setCell(
        sheet,
        row: excelRow,
        column: 1,
        value: TextCellValue(row.tanggalTampil),
        style: rowStyle(centeredStyle),
      );
      _setCell(
        sheet,
        row: excelRow,
        column: 2,
        value: TextCellValue(row.hari),
        style: rowStyle(centeredStyle),
      );
      _setCell(
        sheet,
        row: excelRow,
        column: 3,
        value: TextCellValue(row.nama),
        style: rowStyle(leftStyle),
      );
      _setCell(
        sheet,
        row: excelRow,
        column: 4,
        value: TextCellValue(row.jamMasukTampil),
        style: rowStyle(centeredStyle),
      );
      _setCell(
        sheet,
        row: excelRow,
        column: 5,
        value: TextCellValue(row.jamKeluarTampil),
        style: rowStyle(centeredStyle),
      );

      final String status = row.statusTampil;
      final CellStyle statusStyle = rowStyle(
        centeredStyle.copyWith(
          boldVal: status != '-',
          fontColorHexVal: status == 'Terlambat'
              ? redText
              : status == 'Tepat Waktu'
                  ? greenText
                  : textMuted,
          backgroundColorHexVal: status == 'Terlambat'
              ? redBg
              : status == 'Tepat Waktu'
                  ? greenBg
                  : rowBg,
        ),
      );
      _setCell(
        sheet,
        row: excelRow,
        column: 6,
        value: TextCellValue(status),
        style: statusStyle,
      );

      _setCell(
        sheet,
        row: excelRow,
        column: 7,
        value: TextCellValue(row.koordinatTampil),
        style: rowStyle(centeredStyle),
      );
    }

    // Ringkasan.
    final int summaryRow = dataEndRow + 2;
    final CellIndex summaryStart = CellIndex.indexByColumnRow(
      columnIndex: 0,
      rowIndex: summaryRow,
    );
    sheet.merge(
      summaryStart,
      CellIndex.indexByColumnRow(columnIndex: 7, rowIndex: summaryRow),
      customValue: TextCellValue(
        'Total: ${rows.length} data   |   Tepat Waktu: $tepatWaktu   |   '
        'Terlambat: $terlambat',
      ),
    );
    _styleRange(
      sheet,
      summaryStart,
      CellIndex.indexByColumnRow(columnIndex: 7, rowIndex: summaryRow),
      CellStyle(
        bold: true,
        fontSize: 10,
        fontColorHex: textDark,
        backgroundColorHex: softBg,
        horizontalAlign: HorizontalAlign.Center,
        verticalAlign: VerticalAlign.Center,
      ),
    );
    sheet.setRowHeight(summaryRow, 24);

    final int noteRow = summaryRow + 1;
    final CellIndex noteStart = CellIndex.indexByColumnRow(
      columnIndex: 0,
      rowIndex: noteRow,
    );
    sheet.merge(
      noteStart,
      CellIndex.indexByColumnRow(columnIndex: 7, rowIndex: noteRow),
      customValue: TextCellValue(
        'Laporan ini dibuat otomatis oleh HRIS Mobile.',
      ),
    );
    _styleRange(
      sheet,
      noteStart,
      CellIndex.indexByColumnRow(columnIndex: 7, rowIndex: noteRow),
      CellStyle(
        fontSize: 9,
        italic: true,
        fontColorHex: textMuted,
        horizontalAlign: HorizontalAlign.Center,
        verticalAlign: VerticalAlign.Center,
      ),
    );

    final List<int>? bytes = excel.encode();
    if (bytes == null) {
      throw const LaporanExcelException('Gagal membuat file Excel.');
    }
    return bytes;
  }

  void _setColumnWidths(Sheet sheet) {
    const List<double> widths = <double>[
      6,
      14,
      12,
      26,
      12,
      12,
      16,
      30,
    ];
    for (int i = 0; i < widths.length; i++) {
      sheet.setColumnWidth(i, widths[i]);
    }
  }

  // `setMergedCellStyle` hanya menerapkan style saat ada border, sehingga
  // judul/info tanpa border harus diwarnai manual di seluruh rentang merge.
  void _styleRange(
    Sheet sheet,
    CellIndex start,
    CellIndex end,
    CellStyle style,
  ) {
    for (int row = start.rowIndex; row <= end.rowIndex; row++) {
      for (int column = start.columnIndex; column <= end.columnIndex; column++) {
        sheet
            .cell(
              CellIndex.indexByColumnRow(
                columnIndex: column,
                rowIndex: row,
              ),
            )
            .cellStyle = style;
      }
    }
  }

  void _setCell(
    Sheet sheet, {
    required int row,
    required int column,
    required CellValue value,
    CellStyle? style,
  }) {
    sheet.updateCell(
      CellIndex.indexByColumnRow(columnIndex: column, rowIndex: row),
      value,
      cellStyle: style,
    );
  }

  String _periode(List<LaporanAbsensiRow> rows) {
    DateTime? min;
    DateTime? max;
    for (final LaporanAbsensiRow row in rows) {
      final DateTime? date = row.tanggalDate;
      if (date == null) continue;
      if (min == null || date.isBefore(min)) min = date;
      if (max == null || date.isAfter(max)) max = date;
    }
    if (min == null || max == null) return '-';
    final String awal = '${_duaDigit(min.day)}/${_duaDigit(min.month)}/${min.year}';
    final String akhir = '${_duaDigit(max.day)}/${_duaDigit(max.month)}/${max.year}';
    return awal == akhir ? awal : '$awal s/d $akhir';
  }

  String _tanggalFile(DateTime date) =>
      '${date.year}${_duaDigit(date.month)}${_duaDigit(date.day)}';



  String _duaDigit(int value) => value.toString().padLeft(2, '0');
}

