import 'package:flutter_test/flutter_test.dart';
import 'package:hris_mobile/services/cuti_kategori.dart';

void main() {
  group('CutiKategori.isSakit', () {
    test('mengenali kategori cuti sakit tanpa peduli huruf besar/kecil', () {
      expect(CutiKategori.isSakit('Cuti Sakit'), isTrue);
      expect(CutiKategori.isSakit('cuti sakit'), isTrue);
      expect(CutiKategori.isSakit('  Sakit  '), isTrue);
    });

    test('kategori lain tidak dianggap cuti sakit', () {
      expect(CutiKategori.isSakit('Cuti Tahunan'), isFalse);
      expect(CutiKategori.isSakit('Cuti Khusus'), isFalse);
      expect(CutiKategori.isSakit('Izin Keluar'), isFalse);
      expect(CutiKategori.isSakit(null), isFalse);
      expect(CutiKategori.isSakit(''), isFalse);
    });
  });
}
