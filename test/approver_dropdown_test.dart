import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hris_mobile/services/app_session.dart';
import 'package:hris_mobile/services/leave_leader_service.dart';
import 'package:hris_mobile/widgets/approver_dropdown.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

LeaveLeader _leader(int id, String nama, {bool? isHead}) => LeaveLeader(
      id: id,
      userId: id,
      employeeId: id * 10,
      username: nama.toLowerCase(),
      namaLengkap: nama,
      keterangan: '',
      isHeadDivisi: isHead,
    );

Future<void> _tampilkan(
  WidgetTester tester, {
  required List<LeaveLeader> leaders,
  Set<int> headEmployeeIds = const <int>{},
  int? selectedUserId,
}) {
  return tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: ApproverDropdown(
          leaders: leaders,
          headEmployeeIds: headEmployeeIds,
          selectedUserId: selectedUserId,
          onChanged: (_) {},
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('dropdown hanya menampilkan Head/Atasan Divisi, bukan SLT', (
    WidgetTester tester,
  ) async {
    await _tampilkan(
      tester,
      leaders: <LeaveLeader>[_leader(1, 'A'), _leader(2, 'B')],
      headEmployeeIds: const <int>{20},
    );
    await tester.tap(find.byType(DropdownButtonFormField<int>));
    await tester.pumpAndSettle();

    expect(find.text('Head/Atasan Divisi'), findsOneWidget);
    expect(find.text('B'), findsOneWidget);
    expect(find.text('A'), findsNothing);
    expect(find.text('SLT'), findsNothing);
  });

  testWidgets('penanda server dipakai walau daftar divisi gagal dimuat', (
    WidgetTester tester,
  ) async {
    await _tampilkan(
      tester,
      leaders: <LeaveLeader>[
        _leader(1, 'A', isHead: false),
        _leader(2, 'B', isHead: true),
      ],
    );
    await tester.tap(find.byType(DropdownButtonFormField<int>));
    await tester.pumpAndSettle();

    expect(find.text('B'), findsOneWidget);
    expect(find.text('A'), findsNothing);
  });

  testWidgets('pilihan yang bukan lagi Head/Atasan Divisi dikosongkan', (
    WidgetTester tester,
  ) async {
    await _tampilkan(
      tester,
      leaders: <LeaveLeader>[_leader(1, 'A', isHead: false)],
      selectedUserId: 1,
    );

    expect(tester.takeException(), isNull);
    expect(find.text('Pilih Head/Atasan Divisi'), findsOneWidget);
  });

  test('is_head_divisi dibaca dari berbagai bentuk respons', () {
    bool? baca(dynamic nilai) => LeaveLeader.fromJson(<String, dynamic>{
          'user_id': 1,
          'is_head_divisi': nilai,
        }).isHeadDivisi;

    expect(baca(true), isTrue);
    expect(baca(1), isTrue);
    expect(baca('0'), isFalse);
    expect(baca(null), isNull);
  });

  test('head tunggal langsung terpilih, pilihan sah dipertahankan', () {
    final LeaveLeader ict = _leader(1, 'ICT', isHead: true);
    final LeaveLeader ops = _leader(2, 'Ops', isHead: true);
    final LeaveLeader lama = _leader(3, 'Lama', isHead: false);
    int? pilih(List<LeaveLeader> daftar, int? terpilih) =>
        LeaveLeaderService.pilihOtomatis(daftar, const <int>{}, terpilih);

    expect(pilih(<LeaveLeader>[ict, lama], null), 1);
    expect(pilih(<LeaveLeader>[ict, ops], null), isNull);
    expect(pilih(<LeaveLeader>[ict, ops], 2), 2);
    expect(pilih(<LeaveLeader>[ict], 2), 1);
    expect(pilih(<LeaveLeader>[lama], 3), isNull);
  });

  test('formulir hanya meminta head divisi milik pemohon', () async {
    AppSession.token = 'test-token';
    final List<Uri> diminta = <Uri>[];
    final http.Client client = MockClient((http.Request request) async {
      diminta.add(request.url);
      return http.Response('{"success":true,"data":{"leaders":[]}}', 200);
    });
    await LeaveLeaderService.fetch(milikSaya: true, client: client);
    await LeaveLeaderService.fetch(client: client);

    expect(diminta.first.queryParameters['mine'], '1');
    expect(diminta.last.queryParameters.containsKey('mine'), isFalse);
  });
}
