import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hris_mobile/services/company_profile.dart';
import 'package:hris_mobile/widgets/company_logo_view.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _pngKecil =
    'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJ'
    'AAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==';

void main() {
  setUp(() {
    CompanyProfile.current = const CompanyProfileData(
      name: 'PT Contoh',
      code: 'CMJ',
    );
  });

  testWidgets('menampilkan logo perusahaan dari profil', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'company_logo': _pngKecil,
    });
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: CompanyLogoView())),
    );
    await tester.pump();
    await tester.pump();

    expect(find.byType(Image), findsOneWidget);
    expect(find.byIcon(Icons.business_rounded), findsNothing);
  });

  testWidgets('memakai ikon perusahaan bila logo belum diatur', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: CompanyLogoView())),
    );
    await tester.pump();
    await tester.pump();

    expect(find.byIcon(Icons.business_rounded), findsOneWidget);
  });
}
