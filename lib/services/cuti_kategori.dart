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
}
