import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import 'app_session.dart';
import 'employee_request.dart';
import 'profile_avatar_store.dart';

/// Jabatan dan foto profil pengguna yang baru login.
class LoginProfile {
  const LoginProfile({this.jabatan = '', this.foto});

  final String jabatan;

  /// Data URL atau URL foto; null bila pengguna belum memasang foto.
  final String? foto;

  /// Foto yang tersimpan di perangkat ini untuk akun yang sedang login.
  static Future<String?> fotoTersimpan() async =>
      ProfileAvatarStore.loadImage(await AppSession.resolveUserId());

  /// Mengambil profil dari server dan menyimpan fotonya, sehingga foto juga
  /// tampil di perangkat yang baru pertama kali dipakai. Null bila gagal.
  static Future<LoginProfile?> muat(http.Client client) async {
    try {
      final String? token = await AppSession.resolveToken();
      final int? userId = await AppSession.resolveUserId();
      final int? employeeId = await AppSession.currentEmployeeId();
      final http.Response response = await client
          .get(
            employeeId == null
                ? EmployeeRequest.profileSelf()
                : EmployeeRequest.profile(employeeId),
            headers: ApiConfig.authHeaders(token),
          )
          .timeout(ApiConfig.requestTimeout);
      if (response.statusCode != 200) return null;
      final dynamic json = jsonDecode(response.body);
      dynamic data = json is Map<String, dynamic> ? json['data'] ?? json : json;
      if (data is List && data.isNotEmpty) data = data.first;
      if (data is! Map<String, dynamic>) return null;

      String teks(String kunci) {
        final String nilai = (data[kunci] ?? '').toString().trim();
        return nilai.toLowerCase() == 'null' ? '' : nilai;
      }

      String foto = teks('avatar');
      if (foto.isNotEmpty) {
        // Data lama hanya menyimpan nama file di folder uploads.
        if (!foto.contains('/')) foto = 'uploads/$foto';
        foto = ApiConfig.resolveFileUrl(foto);
        await ProfileAvatarStore.saveImage(userId, foto);
        ProfileAvatarStore.notify();
      }
      return LoginProfile(
        jabatan: <String>['jabatan', 'position_name', 'designation_name']
            .map(teks)
            .firstWhere((String v) => v.isNotEmpty, orElse: () => ''),
        foto: foto.isEmpty ? null : foto,
      );
    } catch (_) {
      return null;
    }
  }
}
