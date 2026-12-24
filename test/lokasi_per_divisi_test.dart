import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hris_mobile/screens/ubah_lokasi_screen.dart';
import 'package:hris_mobile/services/app_session.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// GlassAppBar beranimasi terus, sehingga pumpAndSettle tidak pernah selesai.
Future<void> tenang(WidgetTester tester) async {
  for (int i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 150));
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(
      <String, Object>{'role': 'hr', 'auth_token': 'tok', 'company_id': 1},
    );
    AppSession.role = 'hr';
  });

  group('Atur lokasi per divisi', () {
    Future<List<Map<String, dynamic>>> buka(WidgetTester tester) async {
      final List<Map<String, dynamic>> kiriman = <Map<String, dynamic>>[];
      bool bebas = false;
      final MockClient client = MockClient((http.Request r) async {
        if (r.method == 'POST') {
          kiriman.add(jsonDecode(r.body) as Map<String, dynamic>);
          bebas = true;
          return http.Response('{"success":true}', 200);
        }
        if (r.url.path.endsWith('employees.php')) {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'data': <Map<String, dynamic>>[
                for (final (int id, String nama, int div, String divisi)
                    in <(int, String, int, String)>[
                  (1, 'Budi', 7, 'Marketing'),
                  (2, 'Siti', 7, 'Marketing'),
                  (3, 'Ivan', 8, 'ICT'),
                ])
                  <String, dynamic>{
                    'id': id,
                    'first_name': nama,
                    'full_name': nama,
                    'division_id': div,
                    'division_name': divisi,
                    'location_locked': bebas && div == 7 ? 0 : null,
                  },
              ],
            }),
            200,
          );
        }
        return http.Response(
          jsonEncode(<String, dynamic>{
            'location_required': true,
            'data': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 4,
                'nama_lokasi': 'Kantor Pusat',
                'latitude': '-6.1754',
                'longitude': '106.8272',
                'radius_meter': 100,
              },
            ],
          }),
          200,
        );
      });
      tester.view.physicalSize = const Size(400, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(home: UbahLokasiScreen(companyId: 1, client: client)),
      );
      await tenang(tester);
      await tester.tap(find.text('Atur per divisi'));
      await tenang(tester);
      expect(find.text('2 karyawan • Ikut pengaturan perusahaan'), findsOneWidget);
      await tester.tap(find.text('Marketing'));
      await tenang(tester);
      return kiriman;
    }

    testWidgets('satu divisi dibebaskan setelah dikonfirmasi', (tester) async {
      final List<Map<String, dynamic>> kiriman = await buka(tester);
      await tester.tap(find.text('Bebas absen (tanpa kunci)'));
      await tenang(tester);
      expect(find.textContaining('2 karyawan akan bebas absen'), findsOneWidget);
      expect(kiriman, isEmpty);
      await tester.tap(find.text('Terapkan'));
      await tenang(tester);
      expect(kiriman, <Map<String, dynamic>>[
        <String, dynamic>{
          'action': 'set_division_lock',
          'division_id': 7,
          'mode': 'free',
          'company_id': 1,
        },
      ]);
      expect(find.text('Marketing • Bebas absen'), findsNWidgets(2));
      expect(find.text('ICT • Ikut pengaturan perusahaan'), findsOneWidget);
      await tester.pump(const Duration(seconds: 10));
    });

    testWidgets('dikunci ke lokasi, dan batal tidak mengirim', (tester) async {
      final List<Map<String, dynamic>> kiriman = await buka(tester);
      await tester.tap(find.text('Kantor Pusat').last);
      await tenang(tester);
      expect(find.textContaining('dikunci ke Kantor Pusat'), findsOneWidget);
      await tester.tap(find.text('Batal'));
      await tenang(tester);
      expect(kiriman, isEmpty);

      await tester.tap(find.text('Atur per divisi'));
      await tenang(tester);
      await tester.tap(find.text('Marketing'));
      await tenang(tester);
      await tester.tap(find.text('Kantor Pusat').last);
      await tenang(tester);
      await tester.tap(find.text('Terapkan'));
      await tenang(tester);
      expect(kiriman.single['mode'], 'location');
      expect(kiriman.single['location_id'], 4);
      await tester.pump(const Duration(seconds: 10));
    });
  });
}
