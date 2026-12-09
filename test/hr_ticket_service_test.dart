import 'package:flutter_test/flutter_test.dart';
import 'package:hris_mobile/services/hr_ticket_service.dart';

void main() {
  test('pesan teknis database disembunyikan dari pengguna', () {
    for (final String mentah in <String>[
      'SQLSTATE[HY000]: General error: 1 no such table: hr_ticket_messages',
      'sqllite error: unable to open database file',
      'Exception: PDOException: could not find driver',
    ]) {
      final String aman = HrTicketService.pesanAman(mentah);
      expect(aman, contains('server tiket'), reason: mentah);
      expect(aman.toLowerCase(), isNot(contains('sql')), reason: mentah);
    }
  });

  test('pesan bisnis tetap ditampilkan apa adanya', () {
    for (final String pesan in <String>[
      'Chat tersedia setelah pengajuan disetujui HR',
      'Tiket sudah ditutup. Chat tidak dapat digunakan lagi',
      'Hanya HR yang dapat menutup tiket',
    ]) {
      expect(HrTicketService.pesanAman(pesan), pesan);
    }
  });

  test('pesan kosong memakai fallback', () {
    expect(
      HrTicketService.pesanAman('  '),
      'Terjadi kesalahan. Silakan coba lagi.',
    );
    expect(
      HrTicketService.pesanAman('', fallback: 'Gagal menutup tiket.'),
      'Gagal menutup tiket.',
    );
  });
}
