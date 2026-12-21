import 'package:flutter_test/flutter_test.dart';
import 'package:hris_mobile/services/struktur_company.dart';

void main() {
  group('StrukturCompany.build', () {
    test('menyusun divisi, departemen, jabatan, dan karyawan sesuai relasi',
        () {
      final List<StrukturDivisi> hasil = StrukturCompany.build(
        divisi: const <StrukturUnit>[
          StrukturUnit(id: 1, name: 'IT'),
          StrukturUnit(id: 2, name: 'HR'),
        ],
        departemen: const <StrukturUnit>[
          StrukturUnit(id: 10, name: 'Developer', divisionIds: <int>[1]),
          StrukturUnit(id: 11, name: 'IT Support', divisionIds: <int>[1]),
          StrukturUnit(id: 20, name: 'Recruitment', divisionIds: <int>[2]),
        ],
        jabatan: const <StrukturUnit>[
          StrukturUnit(id: 100, name: 'Programmer'),
          StrukturUnit(id: 101, name: 'Head of ICT'),
        ],
        karyawan: const <StrukturEmployeeInput>[
          StrukturEmployeeInput(
            id: 1000,
            nama: 'Budi',
            departmentId: 10,
            designationId: 100,
          ),
          StrukturEmployeeInput(
            id: 1001,
            nama: 'Sari',
            departmentId: 10,
            designationId: 100,
          ),
          StrukturEmployeeInput(
            id: 1002,
            nama: 'Andi',
            departmentId: 10,
            designationId: 101,
          ),
          StrukturEmployeeInput(
            id: 1003,
            nama: 'Rina',
            departmentId: 20,
            designationName: 'Recruiter',
          ),
        ],
      );

      expect(hasil.map((StrukturDivisi d) => d.nama), <String>['IT', 'HR']);

      final StrukturDivisi it =
          hasil.firstWhere((StrukturDivisi d) => d.nama == 'IT');
      expect(
        it.departemen.map((StrukturDepartemen d) => d.nama),
        <String>['Developer', 'IT Support'],
      );

      final StrukturDepartemen dev = it.departemen
          .firstWhere((StrukturDepartemen d) => d.nama == 'Developer');
      expect(dev.divisionIds, <int>[1]);
      expect(dev.jumlahKaryawan, 3);

      final StrukturJabatan programmer = dev.jabatan
          .firstWhere((StrukturJabatan j) => j.nama == 'Programmer');
      expect(
        programmer.karyawan.map((StrukturKaryawan k) => k.nama),
        <String>['Budi', 'Sari'],
      );

      final StrukturJabatan head = dev.jabatan
          .firstWhere((StrukturJabatan j) => j.nama == 'Head of ICT');
      expect(head.karyawan.single.nama, 'Andi');

      final StrukturDepartemen support = it.departemen
          .firstWhere((StrukturDepartemen d) => d.nama == 'IT Support');
      expect(support.jabatan, isEmpty);
    });

    test('karyawan tanpa departemen masuk ke Tanpa Departemen divisinya',
        () {
      final List<StrukturDivisi> hasil = StrukturCompany.build(
        divisi: const <StrukturUnit>[
          StrukturUnit(id: 1, name: 'Finance'),
        ],
        departemen: const <StrukturUnit>[],
        jabatan: const <StrukturUnit>[],
        karyawan: const <StrukturEmployeeInput>[
          StrukturEmployeeInput(
            id: 1,
            nama: 'Dewi',
            divisionId: 1,
            designationName: 'Staff',
          ),
        ],
      );

      expect(hasil.single.nama, 'Finance');
      expect(hasil.single.departemen.single.nama, 'Tanpa Departemen');
      expect(
        hasil.single.departemen.single.jabatan.single.karyawan.single.nama,
        'Dewi',
      );
    });

    test('departemen tanpa divisi dan karyawan tanpa relasi tetap tampil', () {
      final List<StrukturDivisi> hasil = StrukturCompany.build(
        divisi: const <StrukturUnit>[],
        departemen: const <StrukturUnit>[
          StrukturUnit(id: 5, name: 'Operasional'),
        ],
        jabatan: const <StrukturUnit>[],
        karyawan: const <StrukturEmployeeInput>[
          StrukturEmployeeInput(id: 1, nama: 'Joko', divisionName: 'Gudang'),
        ],
      );

      final StrukturDivisi tanpaDivisi =
          hasil.firstWhere((StrukturDivisi d) => d.nama == 'Tanpa Divisi');
      expect(
        tanpaDivisi.departemen
            .any((StrukturDepartemen d) => d.nama == 'Operasional'),
        isTrue,
      );
      expect(
        tanpaDivisi.departemen
            .any((StrukturDepartemen d) => d.nama == 'Tanpa Departemen'),
        isTrue,
      );
    });

    test('departemen dengan banyak divisi hanya tampil di divisi induk utama',
        () {
      final List<StrukturDivisi> hasil = StrukturCompany.build(
        divisi: const <StrukturUnit>[
          StrukturUnit(id: 1, name: 'IT'),
          StrukturUnit(id: 2, name: 'HR'),
        ],
        departemen: const <StrukturUnit>[
          StrukturUnit(id: 10, name: 'Shared', divisionIds: <int>[1, 2]),
        ],
        jabatan: const <StrukturUnit>[],
        karyawan: const <StrukturEmployeeInput>[],
      );

      final StrukturDivisi it =
          hasil.firstWhere((StrukturDivisi d) => d.id == 1);
      final StrukturDivisi hr =
          hasil.firstWhere((StrukturDivisi d) => d.id == 2);
      expect(it.departemen.map((StrukturDepartemen d) => d.nama),
          <String>['Shared']);
      expect(hr.departemen, isEmpty);
      expect(it.departemen.single.divisionIds, <int>[1]);
    });

    test('jabatan dengan id sama tidak terduplikasi', () {
      final List<StrukturDivisi> hasil = StrukturCompany.build(
        divisi: const <StrukturUnit>[
          StrukturUnit(id: 1, name: 'IT'),
        ],
        departemen: const <StrukturUnit>[
          StrukturUnit(id: 2, name: 'Dev', divisionIds: <int>[1]),
        ],
        jabatan: const <StrukturUnit>[
          StrukturUnit(id: 7, name: 'Programmer'),
        ],
        karyawan: const <StrukturEmployeeInput>[
          StrukturEmployeeInput(
            id: 1,
            nama: 'A',
            departmentId: 2,
            designationId: 7,
          ),
          StrukturEmployeeInput(
            id: 2,
            nama: 'B',
            departmentId: 2,
            designationId: 7,
          ),
        ],
      );

      final StrukturDepartemen dev = hasil.single.departemen.single;
      expect(dev.jabatan, hasLength(1));
      expect(dev.jabatan.single.karyawan, hasLength(2));
    });
  });
}
