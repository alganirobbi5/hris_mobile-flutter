import 'company_option_service.dart';
import 'cuti_kategori.dart';

class PengajuanKategoriService {
  const PengajuanKategoriService._();

  static const List<String> defaultRequestTypes = <String>[
    'Slip Gaji',
    'Surat Teguran',
    'Surat Peringatan',
    'Surat Keterangan Kerja',
    'Surat Keterangan Aktif Kerja',
    'Perubahan Data Pribadi',
    'BPJS & Asuransi',
    'Reimbursement / Klaim',
    'Lainnya',
  ];
  static const List<String> defaultCuti = CutiKategori.daftar;
  static const List<String> defaultIzin = IzinKeluarKategori.daftar;

  static Future<List<String>> requestTypes() async =>
      (await CompanyOptionService.fetch()).requestTypes;

  static Future<List<String>> cuti() async =>
      (await CompanyOptionService.fetch()).leaveCategories;

  static Future<List<String>> izin() async =>
      (await CompanyOptionService.fetch()).izinKeluarCategories;

  static Future<List<String>> cutiDenganSemua() async =>
      <String>['Semua Tipe Cuti', ...await cuti()];

  static Future<List<String>> izinDenganSemua() async =>
      <String>['Semua Tipe Izin', ...await izin()];

  static Future<void> tambahRequestType(String value) =>
      CompanyOptionService.add(
        group: CompanyOptionService.requestTypesGroup,
        value: value,
      );

  static Future<void> hapusRequestType(String value) =>
      CompanyOptionService.delete(
        group: CompanyOptionService.requestTypesGroup,
        value: value,
      );

  static Future<void> tambahCuti(String value) => CompanyOptionService.add(
        group: CompanyOptionService.leaveCategoriesGroup,
        value: value,
      );

  static Future<void> hapusCuti(String value) => CompanyOptionService.delete(
        group: CompanyOptionService.leaveCategoriesGroup,
        value: value,
      );

  static Future<void> tambahIzin(String value) => CompanyOptionService.add(
        group: CompanyOptionService.izinKeluarCategoriesGroup,
        value: value,
      );

  static Future<void> hapusIzin(String value) => CompanyOptionService.delete(
        group: CompanyOptionService.izinKeluarCategoriesGroup,
        value: value,
      );
}
