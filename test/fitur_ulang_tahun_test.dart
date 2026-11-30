import 'package:flutter_test/flutter_test.dart';
import 'package:hris_mobile/services/birthday_service.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });

  test('tanggal lahir dibaca dari berbagai format dan nama field', () {
    expect(
      BirthdayService.tanggalLahirDari(<String, dynamic>{
        'nama': 'Budi',
        'tanggal_lahir': '1995-08-20',
      }),
      '1995-08-20',
    );
    expect(
      BirthdayService.tanggalLahirDari(<String, dynamic>{
        'birth_date': '20-08-1995',
      }),
      '20-08-1995',
    );

    final DateTime? iso = BirthdayService.parseTanggalLahir('1995-08-20');
    expect(iso, isNotNull);
    expect(iso!.year, 1995);
    expect(iso.month, 8);
    expect(iso.day, 20);

    final DateTime? slash = BirthdayService.parseTanggalLahir('20/08/1995');
    expect(slash, isNotNull);
    expect(slash!.month, 8);
    expect(slash.day, 20);

    expect(BirthdayService.parseTanggalLahir(''), isNull);
    expect(BirthdayService.parseTanggalLahir(null), isNull);
  });

  test('hitung hari menuju ulang tahun dan labelnya', () {
    final DateTime sekarang = DateTime(2026, 11, 30, 9);
    final BirthdayPerson hariIni = BirthdayPerson(
      nama: 'Budi',
      tanggalLahir: DateTime(1995, 11, 30),
    );
    final BirthdayPerson besok = BirthdayPerson(
      nama: 'Siti',
      tanggalLahir: DateTime(1998, 12, 1),
    );

    expect(hariIni.hariMenuju(sekarang), 0);
    expect(hariIni.isHariIni(sekarang), isTrue);
    expect(hariIni.labelHariIni(sekarang), 'Hari ini');
    expect(besok.hariMenuju(sekarang), 1);
    expect(besok.labelHariIni(sekarang), 'Besok');
  });
}
