import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'helpers/pump.dart';
import 'package:hris_mobile/screens/kelola_kuota_cuti_screen.dart';
import 'package:hris_mobile/services/app_session.dart';
import 'package:hris_mobile/services/kuota_cuti_log_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

Finder _field(String hint) => find.byWidgetPredicate(
      (Widget widget) =>
          widget is TextField && widget.decoration?.hintText == hint,
    );

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppSession.clear();
    AppSession.token = 'token-kuota';
  });

  testWidgets('alasan dikirim saat mengubah kuota dan pencarian memfilter', (
    WidgetTester tester,
  ) async {
    final List<Map<String, dynamic>> terkirim = <Map<String, dynamic>>[];
    final http.Client client = MockClient((http.Request request) async {
      if (request.url.path.endsWith('/log_kuota_cuti.php')) {
        return http.Response(
          jsonEncode(<String, dynamic>{
            'success': true,
            'data': <dynamic>[],
          }),
          200,
        );
      }
      if (request.method == 'GET') {
        return http.Response(
          jsonEncode(<String, dynamic>{
            'success': true,
            'data': <Map<String, dynamic>>[
              <String, dynamic>{
                'employee_id': 1,
                'nama_lengkap': 'Andi Pratama',
                'username': 'andi.hr',
                'sisa_kuota': 12,
              },
              <String, dynamic>{
                'employee_id': 2,
                'nama_lengkap': 'Budi Santoso',
                'username': 'budi.s',
                'sisa_kuota': 8,
              },
            ],
          }),
          200,
        );
      }
      terkirim.add(jsonDecode(request.body) as Map<String, dynamic>);
      return http.Response(
        jsonEncode(<String, dynamic>{'success': true, 'message': 'OK'}),
        200,
      );
    });

    await tester.pumpWidget(
      MaterialApp(home: KelolaKuotaCutiScreen(httpClient: client)),
    );
    await pumpHinggaTenang(tester);

    expect(find.text('Tambah'), findsOneWidget);
    expect(find.text('Kurangi'), findsOneWidget);
    expect(find.text('Select All'), findsOneWidget);
    expect(find.text('Alasan Perubahan Kuota'), findsOneWidget);
    expect(find.text('Andi Pratama'), findsOneWidget);
    expect(find.text('Budi Santoso'), findsOneWidget);

    expect(
      tester.getTopLeft(_field('Contoh: Penyesuaian kuota tahunan')).dy,
      lessThan(tester.getTopLeft(find.text('Tambah')).dy),
    );

    await tester.enterText(_field('Cari nama atau username karyawan...'), 'budi');
    await pumpHinggaTenang(tester);
    expect(find.text('Andi Pratama'), findsNothing);
    expect(find.text('Budi Santoso'), findsOneWidget);

    await tester.tap(find.text('Select All'));
    await pumpHinggaTenang(tester);
    await tester.enterText(_field('0'), '2');
    await tester.enterText(
      _field('Contoh: Penyesuaian kuota tahunan'),
      'Penyesuaian kuota tahunan',
    );
    await tester.tap(find.text('Tambah'));
    await tester.pump();
    await pumpHinggaTenang(tester);

    expect(terkirim, hasLength(1));
    expect(terkirim.single['employee_ids'], <int>[2]);
    expect(terkirim.single['mode'], 'tambah');
    expect(terkirim.single['reason'], 'Penyesuaian kuota tahunan');

    await tester.tap(find.byTooltip('Bersihkan pencarian'));
    await pumpHinggaTenang(tester);
    expect(find.text('Andi Pratama'), findsOneWidget);
    expect(find.text('Budi Santoso'), findsOneWidget);

    await tester.tap(find.text('Select All'));
    await pumpHinggaTenang(tester);
    expect(find.text('Deselect All'), findsOneWidget);
  });

  testWidgets('log perubahan kuota menampilkan aksi, jumlah, dan alasan', (
    WidgetTester tester,
  ) async {
    final http.Client client = MockClient((http.Request request) async {
      return http.Response(
        jsonEncode(<String, dynamic>{
          'success': true,
          'data': <Map<String, dynamic>>[],
        }),
        200,
      );
    });

    await tester.pumpWidget(
      MaterialApp(
        home: KelolaKuotaCutiScreen(
          httpClient: client,
          logLoader: () async => <KuotaCutiLogItem>[
            const KuotaCutiLogItem(
              tanggal: '2026-11-30T08:00:00Z',
              employeeName: 'Andi Pratama',
              mode: 'tambah',
              days: '2',
              sebelum: '10',
              sesudah: '12',
              reason: 'Penyesuaian kuota tahunan',
            ),
            const KuotaCutiLogItem(
              tanggal: '2026-11-28T08:00:00Z',
              employeeName: 'Budi Santoso',
              mode: 'kurang',
              days: '1',
              sebelum: '8',
              sesudah: '7',
              reason: 'Kuota terpakai di luar sistem',
            ),
          ],
        ),
      ),
    );
    await pumpHinggaTenang(tester);

    expect(find.text('Log Perubahan Kuota Cuti'), findsOneWidget);
    expect(find.text('+Tambah 2 hari'), findsOneWidget);
    expect(find.text('-Kurangi 1 hari'), findsOneWidget);
    expect(find.text('Sisa kuota: 10 → 12 hari'), findsOneWidget);
    expect(find.text('Sisa kuota: 8 → 7 hari'), findsOneWidget);
    expect(find.text('Alasan: Penyesuaian kuota tahunan'), findsOneWidget);
    expect(find.text('Alasan: Kuota terpakai di luar sistem'), findsOneWidget);
    expect(find.text('30/11/2026'), findsOneWidget);
  });
}
