import 'package:http/http.dart' as http;

import 'company_option_service.dart';

/// Satu pintu untuk semua daftar kategori pengajuan.
///
/// Semua halaman (Cuti, Izin Keluar, Tiket HR, riwayat, dan Kelola Kategori)
/// membaca daftar yang sama dari [CompanyOptionService] agar perubahan yang
/// dilakukan HR langsung berlaku di seluruh aplikasi.
class PengajuanKategoriService {
  const PengajuanKategoriService._();

  static Future<List<String>> requestTypes({http.Client? client}) async =>
      (await CompanyOptionService.fetch(client: client)).requestTypes;

  static Future<List<String>> cuti({http.Client? client}) async =>
      (await CompanyOptionService.fetch(client: client)).leaveCategories;

  static Future<List<String>> izin({http.Client? client}) async =>
      (await CompanyOptionService.fetch(client: client)).izinKeluarCategories;

  static Future<List<String>> cutiDenganSemua({http.Client? client}) async =>
      <String>['Semua Tipe Cuti', ...await cuti(client: client)];

  static Future<List<String>> izinDenganSemua({http.Client? client}) async =>
      <String>['Semua Tipe Izin', ...await izin(client: client)];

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
