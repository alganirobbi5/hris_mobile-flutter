import 'package:flutter_test/flutter_test.dart';
import 'package:hris_mobile/config/api_config.dart';
import 'package:hris_mobile/services/employee_request.dart';

void main() {
  test('profil menyertakan employee_id, riwayat_cuti memakai token', () {
    final Uri profil = EmployeeRequest.profile(42);
    final Uri riwayat = EmployeeRequest.leaveHistory(42);

    expect(profil.path, endsWith('/profil.php'));
    expect(profil.queryParameters['employee_id'], '42');
    expect(riwayat.path, endsWith('/riwayat_cuti.php'));
    expect(riwayat.queryParameters['employee_id'], isNull);
    expect(riwayat.queryParameters, isEmpty);
    expect(profil.toString(), startsWith(ApiConfig.baseUrl));
  });

  test('riwayat_cuti sama untuk HR dan karyawan', () {
    final Uri karyawan = EmployeeRequest.leaveHistory(42, role: 'employee');
    final Uri hr = EmployeeRequest.leaveHistory(null, role: 'hr');

    expect(hr.toString(), karyawan.toString());
    expect(hr.path, endsWith('/riwayat_cuti.php'));
  });

  test('riwayat cuti mengirim page, limit, search, date, dan category', () {
    final Uri paged = EmployeeRequest.leaveHistory(
      42,
      page: 2,
      limit: 10,
      search: 'Andi',
      date: '2026-11-30',
      category: 'Cuti Sakit',
    );

    expect(paged.queryParameters['page'], '2');
    expect(paged.queryParameters['limit'], '10');
    expect(paged.queryParameters['search'], 'Andi');
    expect(paged.queryParameters['date'], '2026-11-30');
    expect(paged.queryParameters['category'], 'Cuti Sakit');

    final Uri semua = EmployeeRequest.leaveHistory(
      42,
      category: 'Semua Tipe',
    );
    expect(semua.queryParameters, isEmpty);
  });

  test('payload cuti memakai employee_id dan title yang diterima cuti.php', () {
    final Uri endpoint = EmployeeRequest.leaveCreate();
    final Map<String, dynamic> payload = EmployeeRequest.leaveCreatePayload(
      employeeId: 42,
      title: 'Cuti Tahunan',
      reason: 'Keperluan keluarga',
      startDate: '2026-11-25',
      endDate: '2026-11-26',
      leaderUserId: 9,
    );

    expect(endpoint.path, endsWith('/cuti.php'));
    expect(payload['leader_user_id'], 9);
    expect(payload['employee_id'], 42);
    expect(payload['title'], 'Cuti Tahunan');
    expect(payload['start_date'], '2026-11-25');
    expect(payload['reason'], 'Keperluan keluarga');
    expect(payload.containsKey('replacement_employee_id'), isFalse);
  });

  test('payload cuti menyertakan detail karyawan untuk tampilan HR', () {
    final Map<String, dynamic> payload = EmployeeRequest.leaveCreatePayload(
      employeeId: 42,
      title: 'Cuti Tahunan',
      reason: 'Keperluan keluarga',
      startDate: '2026-11-25',
      endDate: '2026-11-26',
      leaderUserId: 9,
      days: 2,
      employeeName: 'Siti Aminah',
      nik: 'EMP001',
      department: 'HRD',
      position: 'Staff',
    );

    expect(payload['days'], 2);
    expect(payload['employee_name'], 'Siti Aminah');
    expect(payload['nik'], 'EMP001');
    expect(payload['department'], 'HRD');
    expect(payload['position'], 'Staff');
  });

  test('payload cuti menyertakan pengganti bila dipilih', () {
    final Map<String, dynamic> payload = EmployeeRequest.leaveCreatePayload(
      employeeId: 42,
      title: 'Cuti Sakit',
      reason: 'Demos',
      startDate: '2026-11-25',
      endDate: '2026-11-25',
      leaderUserId: 9,
      replacementEmployeeId: 7,
    );

    expect(payload['replacement_employee_id'], 7);
  });

  test('payload cuti setengah hari menyertakan kategori, jam, dan 0.5 hari', () {
    final Map<String, dynamic> payload = EmployeeRequest.leaveCreatePayload(
      employeeId: 42,
      title: 'Cuti Setengah Hari',
      reason: 'Urusan pribadi',
      startDate: '2026-11-30',
      endDate: '2026-11-30',
      leaderUserId: 9,
      days: 0.5,
      category: 'Cuti Setengah Hari',
      startTime: '08:00',
      endTime: '12:00',
    );

    expect(payload['days'], 0.5);
    expect(payload['category'], 'Cuti Setengah Hari');
    expect(payload['start_time'], '08:00');
    expect(payload['end_time'], '12:00');
    expect(payload['start_date'], payload['end_date']);
  });

  test('employee_id kosong ditolak sebelum request dikirim', () {
    expect(() => EmployeeRequest.profile(null),
        throwsA(isA<EmployeeIdMissingException>()));
    expect(
      () => EmployeeRequest.absenMasuk(
        employeeId: null,
        latitude: -6.2,
        longitude: 106.8,
        tanggalLokal: '2026-11-20',
        waktuLokal: '08:00:00',
      ),
      throwsA(isA<EmployeeIdMissingException>()),
    );
  });

  test('pesan absen admin HR spesifik tanpa employee_id palsu', () {
    expect(
      EmployeeRequest.absenUnavailableMessage('hr'),
      contains('belum didukung backend'),
    );
    expect(
      EmployeeRequest.absenUnavailableMessage('HR'),
      contains('belum didukung backend'),
    );
    expect(
      EmployeeRequest.absenUnavailableMessage('employee'),
      contains('employee_id tidak ditemukan'),
    );
  });

  test('payload absen masuk memenuhi validasi absen.php', () {
    final Map<String, dynamic> payload = EmployeeRequest.absenMasuk(
      employeeId: 42,
      latitude: -6.252707,
      longitude: 106.777752,
      tanggalLokal: '2026-11-20',
      waktuLokal: '08:02:17',
    );

    expect(payload['employee_id'], 42);
    expect(payload['latitude'], '-6.252707');
    expect(payload['longitude'], '106.777752');
    expect(payload['tanggal_lokal'], '2026-11-20');
    expect(payload['waktu_lokal'], '08:02:17');
    expect(payload.values.every((dynamic value) => value != null), isTrue);
  });

  test('payload absen masuk mengirim koordinat dan accuracy tanpa selfie', () {
    final Map<String, dynamic> payload = EmployeeRequest.absenMasuk(
      employeeId: 42,
      latitude: -6.252707,
      longitude: 106.777752,
      tanggalLokal: '2026-11-20',
      waktuLokal: '08:02:17',
      accuracy: 12.5,
    );

    expect(payload['latitude'], '-6.252707');
    expect(payload['longitude'], '106.777752');
    expect(payload['gps_accuracy'], '12.50');
    expect(payload.containsKey('selfie'), isFalse);
    expect(payload.containsKey('selfie_path'), isFalse);
    expect(payload.values.every((dynamic value) => value != null), isTrue);
  });

  test('payload absen masuk menyertakan selfie base64 saat tersedia', () {
    const String dataUrl = 'data:image/jpeg;base64,AAAA';
    final Map<String, dynamic> payload = EmployeeRequest.absenMasuk(
      employeeId: 42,
      latitude: -6.252707,
      longitude: 106.777752,
      tanggalLokal: '2026-11-20',
      waktuLokal: '08:02:17',
      selfie: dataUrl,
    );

    expect(payload['selfie'], dataUrl);
  });

  test('payload absen pulang mengirim koordinat dan accuracy tanpa selfie', () {
    final Map<String, dynamic> payload = EmployeeRequest.absenPulang(
      employeeId: 42,
      latitude: -6.252707,
      longitude: 106.777752,
      tanggalLokal: '2026-11-20',
      waktuLokal: '2026-11-20 17:02:38',
      accuracy: 9.25,
    );

    expect(payload['latitude'], '-6.252707');
    expect(payload['longitude'], '106.777752');
    expect(payload['gps_accuracy'], '9.25');
    expect(payload['tanggal_lokal'], '2026-11-20');
    expect(payload['waktu_lokal'], '2026-11-20 17:02:38');
    expect(payload.containsKey('selfie'), isFalse);
    expect(payload.values.every((dynamic value) => value != null), isTrue);
  });

  test('payload absen pulang menyertakan selfie base64 saat tersedia', () {
    const String dataUrl = 'data:image/jpeg;base64,AAAA';
    final Map<String, dynamic> payload = EmployeeRequest.absenPulang(
      employeeId: 42,
      latitude: -6.252707,
      longitude: 106.777752,
      tanggalLokal: '2026-11-20',
      waktuLokal: '2026-11-20 17:02:38',
      accuracy: 9.25,
      selfie: dataUrl,
    );

    expect(payload['selfie'], dataUrl);
    expect(payload['waktu_lokal'], '2026-11-20 17:02:38');
  });

  test('payload absen HR tidak menyertakan employee_id buatan', () {
    const String dataUrl = 'data:image/jpeg;base64,AAAA';
    final Map<String, dynamic> masuk = EmployeeRequest.absenMasukAdmin(
      latitude: -6.252707,
      longitude: 106.777752,
      tanggalLokal: '2026-11-20',
      waktuLokal: '08:02:17',
      accuracy: 12.5,
      selfie: dataUrl,
    );
    final Map<String, dynamic> pulang = EmployeeRequest.absenPulangAdmin(
      latitude: -6.252707,
      longitude: 106.777752,
      tanggalLokal: '2026-11-20',
      waktuLokal: '2026-11-20 17:02:38',
      selfie: dataUrl,
    );

    expect(masuk.containsKey('employee_id'), isFalse);
    expect(masuk['selfie'], dataUrl);
    expect(masuk['gps_accuracy'], '12.50');
    expect(pulang.containsKey('employee_id'), isFalse);
    expect(pulang['selfie'], dataUrl);
  });
}
