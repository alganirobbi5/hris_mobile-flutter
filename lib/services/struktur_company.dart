import 'karyawan_service.dart';

/// Satu unit organisasi (divisi/departemen/jabatan) dari data master.
class StrukturUnit {
  const StrukturUnit({
    required this.id,
    required this.name,
    this.divisionIds = const <int>[],
  });

  final int id;
  final String name;
  final List<int> divisionIds;
}

/// Satu karyawan pada pohon struktur organisasi.
class StrukturKaryawan {
  const StrukturKaryawan({
    required this.id,
    required this.nama,
    required this.jabatan,
    required this.aktif,
    this.avatar = '',
  });

  final int id;
  final String nama;
  final String jabatan;
  final bool aktif;

  /// Nilai foto dari server; kosong bila belum ada foto.
  final String avatar;

  String get inisial {
    final List<String> parts = nama
        .trim()
        .split(RegExp(r'\s+'))
        .where((String part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) {
      return parts.first.substring(0, 1).toUpperCase();
    }
    return '${parts.first.substring(0, 1)}${parts.last.substring(0, 1)}'
        .toUpperCase();
  }
}

/// Sekelompok karyawan dengan jabatan yang sama di dalam satu departemen.
class StrukturJabatan {
  StrukturJabatan({required this.id, required this.nama});

  final int id;
  final String nama;
  final List<StrukturKaryawan> karyawan = <StrukturKaryawan>[];
}

/// Departemen beserta jabatan dan karyawan yang bernaung di bawahnya.
class StrukturDepartemen {
  StrukturDepartemen({
    required this.id,
    required this.nama,
    required this.divisionIds,
  });

  final int id;
  final String nama;
  final List<int> divisionIds;
  final List<StrukturJabatan> jabatan = <StrukturJabatan>[];

  int get jumlahKaryawan => jabatan.fold<int>(
        0,
        (int total, StrukturJabatan item) => total + item.karyawan.length,
      );
}

/// Divisi beserta daftar departemen di bawahnya.
class StrukturDivisi {
  StrukturDivisi({required this.id, required this.nama});

  final int id;
  final String nama;
  final List<StrukturDepartemen> departemen = <StrukturDepartemen>[];

  int get jumlahKaryawan => departemen.fold<int>(
        0,
        (int total, StrukturDepartemen item) => total + item.jumlahKaryawan,
      );
}

/// Input karyawan untuk [StrukturCompany.build].
class StrukturEmployeeInput {
  const StrukturEmployeeInput({
    required this.id,
    required this.nama,
    this.username = '',
    this.departmentId = 0,
    this.divisionId = 0,
    this.designationId = 0,
    this.designationName = '',
    this.divisionName = '',
    this.aktif = true,
    this.avatar = '',
  });

  final int id;
  final String nama;
  final String username;
  final int departmentId;
  final int divisionId;
  final int designationId;
  final String designationName;
  final String divisionName;
  final bool aktif;
  final String avatar;

  String get namaTampil => nama.trim().isNotEmpty ? nama.trim() : username;

  factory StrukturEmployeeInput.fromKaryawan(KaryawanItem item) {
    return StrukturEmployeeInput(
      id: item.id,
      nama: item.namaLengkap,
      username: item.username,
      departmentId: item.departmentId,
      divisionId: item.divisionId,
      designationId: item.designationId,
      designationName: item.jabatan,
      divisionName: item.divisi,
      aktif: item.statusAktif,
      avatar: item.avatar,
    );
  }
}

/// Menyusun pohon organisasi BOD -> Divisi -> Departemen -> Jabatan -> Karyawan.
///
/// Data yang relasinya belum lengkap tetap ditampilkan pada kelompok
/// "Tanpa Divisi"/"Tanpa Departemen" agar tidak hilang.
class StrukturCompany {
  const StrukturCompany._();

  static String _kunciJabatan(int id, String nama) =>
      id > 0 ? 'id:$id' : 'nama:${nama.trim().toLowerCase()}';

  static List<StrukturDivisi> build({
    required List<StrukturUnit> divisi,
    required List<StrukturUnit> departemen,
    required List<StrukturUnit> jabatan,
    required List<StrukturEmployeeInput> karyawan,
  }) {
    final Map<int, String> namaDivisi = <int, String>{
      for (final StrukturUnit item in divisi)
        if (item.id > 0) item.id: item.name,
    };
    final Map<int, String> namaJabatan = <int, String>{
      for (final StrukturUnit item in jabatan)
        if (item.id > 0) item.id: item.name,
    };

    final List<StrukturDivisi> hasil = <StrukturDivisi>[];
    final Map<int, StrukturDivisi> divisiById = <int, StrukturDivisi>{};

    StrukturDivisi divisiUntuk(int? id, {String namaCadangan = ''}) {
      final int key = id ?? 0;
      final StrukturDivisi? existing = divisiById[key];
      if (existing != null) return existing;
      final String nama = (namaDivisi[key] ?? namaCadangan).trim();
      final StrukturDivisi baru = StrukturDivisi(
        id: key,
        nama: nama.isNotEmpty
            ? nama
            : (key > 0 ? 'Divisi #$key' : 'Tanpa Divisi'),
      );
      divisiById[key] = baru;
      hasil.add(baru);
      return baru;
    }

    for (final StrukturUnit item in divisi) {
      divisiUntuk(item.id);
    }

    final Map<int, StrukturDepartemen> departemenById =
        <int, StrukturDepartemen>{};
    for (final StrukturUnit item in departemen) {
      // Divisi adalah induk departemen. Bila data lama punya beberapa relasi,
      // hanya relasi utama (pertama) yang dipakai agar pohon tetap satu induk.
      final int? indukId =
          item.divisionIds.isNotEmpty ? item.divisionIds.first : null;
      final StrukturDivisi induk = divisiUntuk(indukId);
      final StrukturDepartemen dept = StrukturDepartemen(
        id: item.id,
        nama: item.name,
        divisionIds: indukId == null ? const <int>[] : <int>[indukId],
      );
      induk.departemen.add(dept);
      if (item.id > 0) departemenById[item.id] = dept;
    }

    for (final StrukturEmployeeInput orang in karyawan) {
      final StrukturDepartemen? dept = orang.departmentId > 0
          ? departemenById[orang.departmentId]
          : null;

      final StrukturDepartemen tempat;
      if (dept != null) {
        tempat = dept;
      } else {
        final StrukturDivisi induk = divisiUntuk(
          orang.divisionId > 0 ? orang.divisionId : null,
          namaCadangan: orang.divisionName,
        );
        tempat = induk.departemen.firstWhere(
          (StrukturDepartemen d) => d.id == 0 && d.nama == 'Tanpa Departemen',
          orElse: () {
            final StrukturDepartemen baru = StrukturDepartemen(
              id: 0,
              nama: 'Tanpa Departemen',
              divisionIds:
                  induk.id > 0 ? <int>[induk.id] : const <int>[],
            );
            induk.departemen.add(baru);
            return baru;
          },
        );
      }

      final int jabatanId = orang.designationId;
      final String namaJab =
          (namaJabatan[jabatanId] ?? orang.designationName).trim();
      final String kunci = _kunciJabatan(jabatanId, namaJab);
      final StrukturJabatan kelompok = tempat.jabatan.firstWhere(
        (StrukturJabatan j) => _kunciJabatan(j.id, j.nama) == kunci,
        orElse: () {
          final StrukturJabatan baru = StrukturJabatan(
            id: jabatanId,
            nama: namaJab.isEmpty ? 'Tanpa Jabatan' : namaJab,
          );
          tempat.jabatan.add(baru);
          return baru;
        },
      );
      kelompok.karyawan.add(
        StrukturKaryawan(
          id: orang.id,
          nama: orang.namaTampil,
          jabatan: orang.designationName,
          aktif: orang.aktif,
          avatar: orang.avatar,
        ),
      );
    }

    for (final StrukturDivisi item in hasil) {
      item.departemen.sort((StrukturDepartemen a, StrukturDepartemen b) {
        if (a.id == 0 && b.id == 0) {
          return a.nama.toLowerCase().compareTo(b.nama.toLowerCase());
        }
        if (a.id == 0) return 1;
        if (b.id == 0) return -1;
        return a.nama.toLowerCase().compareTo(b.nama.toLowerCase());
      });
      for (final StrukturDepartemen dept in item.departemen) {
        dept.jabatan.sort(
          (StrukturJabatan a, StrukturJabatan b) =>
              a.nama.toLowerCase().compareTo(b.nama.toLowerCase()),
        );
        for (final StrukturJabatan kelompok in dept.jabatan) {
          kelompok.karyawan.sort(
            (StrukturKaryawan a, StrukturKaryawan b) =>
                a.nama.toLowerCase().compareTo(b.nama.toLowerCase()),
          );
        }
      }
    }
    return hasil;
  }
}
