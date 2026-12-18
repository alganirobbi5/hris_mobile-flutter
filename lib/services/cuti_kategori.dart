class CutiKategori {
  const CutiKategori._();

  static const String cutiKhusus = 'Cuti Khusus';
  static const String cutiTahunan = 'Cuti Tahunan';
  static const String cutiSakit = 'Cuti Sakit';
  static const String alpa = 'Alpa';
  static const String cutiUnpaid = 'Cuti Unpaid';
  static const String cutiSetengahHari = 'Cuti Setengah Hari';

  static const List<String> daftar = <String>[
    cutiKhusus,
    cutiTahunan,
    cutiSakit,
    alpa,
    cutiUnpaid,
    cutiSetengahHari,
  ];

  static const List<String> daftarDenganSemua = <String>[
    'Semua Tipe',
    ...daftar,
  ];

  static bool isSetengahHari(String? value) =>
      (value ?? '').trim() == cutiSetengahHari;

  /// True untuk kategori cuti sakit (mis. "Cuti Sakit"). Nama kategori bisa
  /// diubah HR, jadi pencocokan dilakukan tanpa peduli huruf besar/kecil.
  static bool isSakit(String? value) =>
      (value ?? '').trim().toLowerCase().contains('sakit');
}

class IzinKeluarKategori {
  const IzinKeluarKategori._();

  static const String tugasLuarKantor = 'Tugas Luar Kantor';
  static const String keperluanPribadi = 'Keperluan Pribadi';
  static const String keperluanKeluarga = 'Keperluan Keluarga';
  static const String urusanKesehatan = 'Urusan Kesehatan / Medis';
  static const String lainnya = 'Lainnya';

  static const List<String> daftar = <String>[
    tugasLuarKantor,
    keperluanPribadi,
    keperluanKeluarga,
    urusanKesehatan,
    lainnya,
  ];

  static const List<String> daftarDenganSemua = <String>[
    'Semua Tipe Izin',
    ...daftar,
  ];
}
