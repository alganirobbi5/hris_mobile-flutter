import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hris_mobile/models/lampiran_pengumuman.dart';
import 'package:hris_mobile/screens/detail_pengumuman_screen.dart';
import 'package:hris_mobile/screens/pengumuman_screen.dart';
import 'package:hris_mobile/screens/tambah_pengumuman_screen.dart';
import 'package:hris_mobile/services/app_session.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    await initializeDateFormatting('id_ID', null);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppSession.clear();
  });

  testWidgets('nomor pengumuman tampil pada kartu dan detail', (
    WidgetTester tester,
  ) async {
    final http.Client client = MockClient((http.Request request) async {
      return http.Response(
        jsonEncode(<String, dynamic>{
          'data': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 1,
              'judul': 'Libur Nasional',
              'isi': 'Perusahaan libur pada tanggal tersebut.',
              'tanggal': '2026-11-30',
              'announcement_number': '001/HRD/XI/2026',
            },
          ],
        }),
        200,
      );
    });

    await tester.pumpWidget(
      MaterialApp(home: PengumumanScreen(httpClient: client)),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    for (int i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(find.text('001/HRD/XI/2026'), findsOneWidget);

    await tester.tap(find.text('Libur Nasional'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Detail Pengumuman'), findsOneWidget);
    expect(find.text('001/HRD/XI/2026'), findsNWidgets(2));
  });

  testWidgets('form buat pengumuman menjelaskan nomor otomatis', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: TambahPengumumanScreen()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(
      find.text('Nomor pengumuman digenerate otomatis oleh sistem.'),
      findsOneWidget,
    );
  });

  testWidgets('gambar lampiran pada detail bisa dibuka layar penuh', (
    WidgetTester tester,
  ) async {
    const String pngBase64 =
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8DwHwAFAAH/q842iQAAAABJRU5ErkJggg==';
    final LampiranPengumuman lampiran = LampiranPengumuman(
      dataUrl: 'data:image/png;base64,$pngBase64',
      namaFile: 'foto.png',
      mime: 'image/png',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: DetailPengumumanScreen(
          judul: 'Judul pengumuman',
          isi: 'Isi pengumuman',
          tanggal: '2026-12-03',
          lampiran: lampiran.toJsonValue(),
          namaLampiran: 'foto.png',
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('LAMPIRAN'), findsOneWidget);
    expect(find.byIcon(Icons.fullscreen_rounded), findsOneWidget);

    await tester.tap(find.byIcon(Icons.fullscreen_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(InteractiveViewer), findsOneWidget);
    expect(find.text('foto.png'), findsWidgets);
    expect(find.byIcon(Icons.share_outlined), findsWidgets);
    expect(find.byIcon(Icons.open_in_browser), findsNothing);
  });

  testWidgets('lampiran dokumen pada detail memakai tombol unduh', (
    WidgetTester tester,
  ) async {
    final LampiranPengumuman lampiran = LampiranPengumuman(
      dataUrl: 'data:application/pdf;base64,JVBERi0xLjQK',
      namaFile: 'panduan.pdf',
      mime: 'application/pdf',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: DetailPengumumanScreen(
          judul: 'Judul pengumuman',
          isi: 'Isi pengumuman',
          tanggal: '2026-12-03',
          lampiran: lampiran.toJsonValue(),
          namaLampiran: 'panduan.pdf',
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byIcon(Icons.download_rounded), findsOneWidget);
    expect(find.byIcon(Icons.fullscreen_rounded), findsNothing);
    expect(find.byIcon(Icons.share_outlined), findsOneWidget);

    await tester.tap(find.byIcon(Icons.download_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Detail Pengumuman'), findsOneWidget);
  });

  testWidgets('pratinjau video tetap berada di dalam aplikasi', (
    WidgetTester tester,
  ) async {
    final LampiranPengumuman lampiran = LampiranPengumuman(
      dataUrl: 'data:video/mp4;base64,AAAA',
      namaFile: 'sosialisasi.mp4',
      mime: 'video/mp4',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: DetailPengumumanScreen(
          judul: 'Judul pengumuman',
          isi: 'Isi pengumuman',
          tanggal: '2026-12-03',
          lampiran: lampiran.toJsonValue(),
          namaLampiran: 'sosialisasi.mp4',
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byIcon(Icons.fullscreen_rounded), findsOneWidget);
    expect(find.byIcon(Icons.download_rounded), findsNothing);

    await tester.tap(find.byIcon(Icons.fullscreen_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byIcon(Icons.open_in_new), findsNothing);
    expect(find.byIcon(Icons.open_in_browser), findsNothing);
    expect(find.byIcon(Icons.share_outlined), findsWidgets);
  });
}
