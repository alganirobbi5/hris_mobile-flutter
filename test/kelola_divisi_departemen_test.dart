import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hris_mobile/screens/kelola_divisi_departemen_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
      'memilih tab menggeser halaman struktur, divisi, departemen, dan jabatan',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});

    await tester.pumpWidget(
      const MaterialApp(home: KelolaDivisiDepartemenScreen()),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    final PageView pageView = tester.widget<PageView>(find.byType(PageView));
    final PageController controller = pageView.controller!;
    expect(controller.page, 0);
    expect(find.text('Board of Directors (BOD)'), findsOneWidget);

    await tester.tap(find.text('Divisi'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(controller.page, 1);
    expect(find.text('Daftar Divisi'), findsOneWidget);

    await tester.tap(find.text('Departemen'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(controller.page, 2);
    expect(find.text('Daftar Departemen'), findsOneWidget);

    await tester.tap(find.text('Jabatan'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(controller.page, 3);
    expect(find.text('Daftar Jabatan'), findsOneWidget);
  });
}
