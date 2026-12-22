import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hris_mobile/services/leave_leader_service.dart';
import 'package:hris_mobile/widgets/approver_dropdown.dart';

void main() {
  testWidgets('dropdown mengurutkan Head Divisi lalu SLT', (
    WidgetTester tester,
  ) async {
    const List<LeaveLeader> leaders = <LeaveLeader>[
      LeaveLeader(
        id: 1,
        userId: 1,
        employeeId: 10,
        username: 'a',
        namaLengkap: 'A',
        keterangan: '',
      ),
      LeaveLeader(
        id: 2,
        userId: 2,
        employeeId: 20,
        username: 'b',
        namaLengkap: 'B',
        keterangan: '',
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ApproverDropdown(
            leaders: leaders,
            headEmployeeIds: const <int>{20},
            selectedUserId: null,
            onChanged: (_) {},
          ),
        ),
      ),
    );

    await tester.tap(find.byType(DropdownButtonFormField<int>));
    await tester.pumpAndSettle();

    expect(find.text('Head Divisi'), findsOneWidget);
    expect(find.text('SLT'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('B')).dy,
      lessThan(tester.getTopLeft(find.text('A')).dy),
    );
  });
}
