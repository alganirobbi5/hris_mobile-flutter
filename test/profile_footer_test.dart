import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'helpers/pump.dart';
import 'package:hris_mobile/config/app_version.dart';
import 'package:hris_mobile/screens/main_screen.dart';
import 'package:hris_mobile/screens/menu_lainnya_screen.dart';
import 'package:hris_mobile/screens/settings_screen.dart';
import 'package:hris_mobile/widgets/dashboard_identity_badges.dart';
import 'package:hris_mobile/widgets/glass_bottom_nav.dart';
import 'package:shared_preferences/shared_preferences.dart';

double _posisiY(WidgetTester tester, String teks) {
  return tester.getCenter(find.text(teks)).dy;
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets('Profile karyawan menampilkan Logout dan versi di paling bawah', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: MenuLainnyaScreen()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.scrollUntilVisible(find.text('Logout'), 600);
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Logout'), findsOneWidget);
    expect(find.text(AppVersion.label), findsOneWidget);
    expect(
      _posisiY(tester, AppVersion.label),
      greaterThan(_posisiY(tester, 'Logout')),
    );
  });

  testWidgets('Profile HR menampilkan Logout dan versi di paling bawah', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: SettingsScreen(isHr: true, canApprove: false),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.scrollUntilVisible(find.text('Logout'), 600);
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Logout'), findsOneWidget);
    expect(find.text(AppVersion.label), findsOneWidget);
    expect(
      _posisiY(tester, AppVersion.label),
      greaterThan(_posisiY(tester, 'Logout')),
    );
  });

  testWidgets('tab Profile tidak menampilkan logo dan nama perusahaan di header', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: MainScreen()));
    await pumpHinggaTenang(tester);

    expect(find.byType(DashboardIdentityBadges), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byType(GlassBottomNav),
        matching: find.text('Profile'),
      ),
    );
    await pumpHinggaTenang(tester);

    expect(find.byType(DashboardIdentityBadges), findsNothing);
  });
}
