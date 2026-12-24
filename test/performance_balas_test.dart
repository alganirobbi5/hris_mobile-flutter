import 'package:flutter_test/flutter_test.dart';
import 'package:hris_mobile/screens/performance_management_screen.dart';

void main() {
  const Map<String, dynamic> item = <String, dynamic>{'id': 1, 'employee_id': 101};

  test('pemilik pengajuan langsung bisa membalas tanpa mengunduh', () {
    expect(bolehBalasPerformance(item, employeeId: 101, sudahUnduh: false), isTrue);
  });

  test('karyawan yang ditunjuk perlu mengunduh lampiran dahulu', () {
    expect(bolehBalasPerformance(item, employeeId: 103, sudahUnduh: false), isFalse);
    expect(bolehBalasPerformance(item, employeeId: 103, sudahUnduh: true), isTrue);
  });

  test('pengajuan tanpa identitas pemilik tidak dianggap milik sendiri', () {
    expect(
      bolehBalasPerformance(const <String, dynamic>{}, employeeId: null, sudahUnduh: false),
      isFalse,
    );
  });
}
