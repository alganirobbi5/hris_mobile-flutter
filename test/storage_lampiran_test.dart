import 'package:flutter_test/flutter_test.dart';
import 'package:hris_mobile/config/api_config.dart';

void main() {
  test('lampiran storage relatif diarahkan ke proxy lampiran', () {
    final String url =
        ApiConfig.resolveFileUrl('storage/medical_claim/klaim_medis.pdf');
    expect(url, contains('lampiran_file.php'));
    expect(url, contains('storage%2Fmedical_claim%2Fklaim_medis.pdf'));
  });

  test('URL absolut storage tetap diarahkan ke proxy lampiran', () {
    final String url = ApiConfig.resolveFileUrl(
      'https://hris.example/HRM/storage/cuti/surat_cuti.pdf',
    );
    expect(url, contains('lampiran_file.php'));
    expect(url, contains('storage%2Fcuti%2Fsurat_cuti.pdf'));
  });

  test('lampiran uploads lama tetap diarahkan ke proxy lampiran', () {
    final String url =
        ApiConfig.resolveFileUrl('uploads/pengumuman/foto.png');
    expect(url, contains('uploads%2Fpengumuman%2Ffoto.png'));
  });

  test('managedRelativePath mengenali uploads dan storage', () {
    expect(
      ApiConfig.managedRelativePath(
        '/var/www/html/HRM/uploads/pengumuman/a.png',
      ),
      'uploads/pengumuman/a.png',
    );
    expect(
      ApiConfig.managedRelativePath('https://host/HRM/storage/tiket_hr/b.pdf'),
      'storage/tiket_hr/b.pdf',
    );
    expect(ApiConfig.managedRelativePath('laporan.pdf'), isNull);
  });
}
