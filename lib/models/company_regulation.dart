import 'package:intl/intl.dart';

import 'lampiran_pengumuman.dart';

class CompanyRegulationDoc {
  const CompanyRegulationDoc(this.raw);

  final Map<String, dynamic> raw;

  static String _teks(dynamic value, [String fallback = '-']) {
    final String teks = (value ?? '').toString().trim();
    if (teks.isEmpty || teks.toLowerCase() == 'null') return fallback;
    return teks;
  }

  static String formatTanggal(dynamic value) {
    final String teks = _teks(value, '');
    if (teks.isEmpty) return '-';
    final DateTime? parsed = DateTime.tryParse(teks);
    if (parsed == null) return teks;
    return DateFormat('d MMMM yyyy', 'id_ID').format(parsed);
  }

  String get nomor =>
      _teks(raw['document_number'] ?? raw['nomor'] ?? raw['nomor_dokumen'], 'REGULASI');

  String get judul => _teks(raw['judul'] ?? raw['title'], 'Dokumen Regulasi');

  String get divisi =>
      _teks(raw['division_name'] ?? raw['divisi'] ?? raw['division'], 'Semua Divisi');

  String get kategori => _teks(raw['kategori'] ?? raw['category'], '-');

  String get divisiLabel {
    final String k = kategori.trim();
    if (k.isEmpty || k == '-') return divisi;
    return '$divisi, $k';
  }

  String get deskripsi => _teks(raw['deskripsi'] ?? raw['description'], '');

  String get tanggal => formatTanggal(
        raw['created_at'] ??
            raw['tanggal'] ??
            raw['date'] ??
            raw['updated_at'],
      );

  List<LampiranPengumuman> get lampiran {
    final List<LampiranPengumuman> items =
        LampiranPengumuman.listFromJsonValue(
      raw['attachments'] ?? raw['lampiran'],
      namaFileFallback: _teks(
        raw['attachment_name'] ?? raw['nama_file'],
        'dokumen',
      ),
    );
    if (items.isNotEmpty) return items;
    final String sumber = _teks(
      raw['file_url'] ?? raw['file'] ?? raw['lampiran'] ?? raw['url'],
      '',
    );
    if (sumber.isEmpty) return const <LampiranPengumuman>[];
    final LampiranPengumuman? satu = LampiranPengumuman.fromJsonValue(
      sumber,
      namaFileFallback: _teks(
        raw['attachment_name'] ?? raw['nama_file'],
        'dokumen',
      ),
    );
    return satu == null ? const <LampiranPengumuman>[] : <LampiranPengumuman>[satu];
  }
}
