import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hris_mobile/services/notif_badge_service.dart';
import 'package:hris_mobile/widgets/badge_dot.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    NotifBadgeService.unread.value = <String>{};
  });

  test('pin muncul saat ada data baru dan hilang setelah dibaca', () async {
    await NotifBadgeService.tandaiTipe('leave_request');
    expect(NotifBadgeService.unread.value, contains('cuti'));

    await NotifBadgeService.tandaiDibaca('cuti');
    expect(NotifBadgeService.unread.value, isNot(contains('cuti')));
  });

  test('tipe notifikasi dipetakan ke fitur yang tepat', () {
    expect(NotifBadgeService.fiturDariTipe('izin_keluar'), 'cuti');
    expect(NotifBadgeService.fiturDariTipe('announcement'), 'pengumuman');
    expect(NotifBadgeService.fiturDariTipe('hr_ticket'), 'tiket_hr');
    expect(NotifBadgeService.fiturDariTipe('pay_slip'), 'pay_slip');
    expect(NotifBadgeService.fiturDariTipe('attendance_reminder'), 'absen');
    expect(NotifBadgeService.fiturDariTipe('resign_request'), 'resign');
    expect(NotifBadgeService.fiturDariTipe('company_regulation'), 'regulasi');
    expect(NotifBadgeService.fiturDariTipe('route_plan'), 'route_plan');
    expect(NotifBadgeService.fiturDariTipe('asal-asalan'), isNull);
  });

  testWidgets('BadgeDot tampil hanya untuk fitur yang punya data baru', (
    WidgetTester tester,
  ) async {
    NotifBadgeService.unread.value = <String>{'pay_slip'};
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Row(
            children: <Widget>[
              BadgeDot(fitur: 'pay_slip', child: Icon(Icons.receipt)),
              BadgeDot(fitur: 'medical', child: Icon(Icons.medical_services)),
            ],
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.bySemanticsLabel('Ada data baru'), findsOneWidget);

    NotifBadgeService.unread.value = <String>{};
    await tester.pump();
    expect(find.bySemanticsLabel('Ada data baru'), findsNothing);
  });
}
