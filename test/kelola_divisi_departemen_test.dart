import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hris_mobile/screens/kelola_divisi_departemen_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('memilih tab menggeser halaman divisi, departemen, dan jabatan',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});

    await tester.pumpWidget(
      const MaterialApp(home: KelolaDivisiDepartemenScreen()),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Daftar Divisi'), findsOneWidget);
    final PageView pageView = tester.widget<PageView>(find.byType(PageView));
    final PageController controller = pageView.controller!;
    expect(controller.page, 0);

    await tester.tap(find.text('Departemen'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    expect(controller.page, greaterThan(0));
    expect(controller.page, lessThan(1));
    await tester.pump(const Duration(milliseconds: 400));
    expect(controller.page, 1);
    expect(find.text('Daftar Departemen'), findsOneWidget);

    await tester.tap(find.text('Jabatan'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(controller.page, 2);
    expect(find.text('Daftar Jabatan'), findsOneWidget);
  });
}
