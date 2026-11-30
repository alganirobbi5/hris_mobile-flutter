import 'package:shared_preferences/shared_preferences.dart';

import 'cuti_kategori.dart';

class PengajuanKategoriService {
  const PengajuanKategoriService._();

  static const String _requestTypesKey = 'pengajuan_request_types_v1';
  static const String _cutiKey = 'pengajuan_cuti_categories_v1';
  static const String _izinKey = 'pengajuan_izin_categories_v1';

  static const List<String> defaultRequestTypes = <String>[
    'Slip Gaji',
    'Surat Keterangan Kerja',
    'Perubahan Data Pribadi',
    'BPJS & Asuransi',
    'Reimbursement / Klaim',
    'Lainnya',
  ];
  static const List<String> defaultCuti = CutiKategori.daftar;
  static const List<String> defaultIzin = IzinKeluarKategori.daftar;

  static Future<List<String>> requestTypes() =>
      _baca(_requestTypesKey, defaultRequestTypes);

  static Future<List<String>> cuti() => _baca(_cutiKey, defaultCuti);

  static Future<List<String>> izin() => _baca(_izinKey, defaultIzin);

  static Future<List<String>> cutiDenganSemua() async =>
      <String>['Semua Tipe Cuti', ...await cuti()];

  static Future<List<String>> izinDenganSemua() async =>
      <String>['Semua Tipe Izin', ...await izin()];

  static Future<void> simpanRequestTypes(List<String> values) =>
      _simpan(_requestTypesKey, defaultRequestTypes, values);

  static Future<void> simpanCuti(List<String> values) =>
      _simpan(_cutiKey, defaultCuti, values);

  static Future<void> simpanIzin(List<String> values) =>
      _simpan(_izinKey, defaultIzin, values);

  static Future<List<String>> _baca(String key, List<String> fallback) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final List<String>? tersimpan = prefs.getStringList(key);
    return _bersihkan(tersimpan ?? fallback, fallback);
  }

  static Future<void> _simpan(
    String key,
    List<String> fallback,
    List<String> values,
  ) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(key, _bersihkan(values, fallback));
  }

  static List<String> _bersihkan(List<String> values, List<String> fallback) {
    final Set<String> dilihat = <String>{};
    final List<String> hasil = <String>[];
    for (final String value in values) {
      final String teks = value.trim();
      if (teks.isEmpty) continue;
      if (dilihat.add(teks.toLowerCase())) hasil.add(teks);
    }
    if (hasil.isEmpty) return List<String>.from(fallback);
    return hasil;
  }
}
