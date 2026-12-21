import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hris_mobile/screens/tambah_karyawan_screen.dart';
import 'package:hris_mobile/services/app_session.dart';
import 'package:hris_mobile/utils/whatsapp_helper.dart';
import 'package:hris_mobile/widgets/app_text_field.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppSession.clear();
    AppSession.token = 'test-token';
  });

  test('normalisasi dan validasi nomor WhatsApp', () {
    expect(WhatsAppHelper.normalizePhone('08123456789'), '628123456789');
    expect(WhatsAppHelper.normalizePhone('628123456789'), '628123456789');
    expect(WhatsAppHelper.normalizePhone(' 0812-3456-789 '), '628123456789');
    expect(WhatsAppHelper.normalizePhone('8123456789'), '628123456789');
    expect(WhatsAppHelper.isValidPhone('08123'), isFalse);
    expect(WhatsAppHelper.validatePhone(''), isNull);
    expect(
      WhatsAppHelper.validatePhone('12345'),
      'No. HP harus diawali 08 atau 628',
    );
  });

  testWidgets('form menampilkan field yang dibutuhkan dan validasi wajib', (
    WidgetTester tester,
  ) async {
    final List<Map<String, dynamic>> terkirim = <Map<String, dynamic>>[];
    await tester.pumpWidget(
      MaterialApp(home: TambahKaryawanScreen(httpClient: _client(terkirim))),
    );
    await _settle(tester);

    for (final String label in <String>[
      'NAMA DEPAN',
      'NAMA BELAKANG',
      'JENIS KELAMIN',
      'EMAIL',
      'NO. HP (WHATSAPP)',
      'DIVISI',
      'DEPARTEMEN',
      'JABATAN',
      'NIK',
      'TANGGAL LAHIR',
      'USERNAME (UNTUK LOGIN)',
      'PASSWORD',
    ]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }

    for (final String label in <String>[
      'NAMA POSISI',
      'TEMPAT LAHIR',
      'ALAMAT LENGKAP',
      'STATUS KARYAWAN',
      'NO. KTP',
      'NPWP',
      'BPJS KESEHATAN',
      'BPJS KETENAGAKERJAAN',
      'NAMA BANK',
      'NO. REKENING',
      'TANGGAL BERGABUNG',
      'NAMA KONTAK DARURAT',
      'NO. HP KONTAK DARURAT',
    ]) {
      expect(find.text(label), findsNothing, reason: label);
    }

    await tester.ensureVisible(find.text('Simpan Karyawan'));
    await tester.tap(find.text('Simpan Karyawan'));
    await tester.pump();

    expect(find.text('Nama Depan wajib diisi'), findsOneWidget);
    expect(find.text('Nama Belakang wajib diisi'), findsOneWidget);
    expect(find.text('Jenis Kelamin wajib dipilih'), findsOneWidget);
    expect(find.text('Email wajib diisi'), findsOneWidget);
    expect(find.text('Username wajib diisi'), findsOneWidget);
    expect(find.text('Password wajib diisi'), findsOneWidget);
    expect(terkirim, isEmpty);
  });

  testWidgets('email wajib berformat valid', (WidgetTester tester) async {
    final List<Map<String, dynamic>> terkirim = <Map<String, dynamic>>[];
    await tester.pumpWidget(
      MaterialApp(home: TambahKaryawanScreen(httpClient: _client(terkirim))),
    );
    await _settle(tester);

    await _isiWajib(tester, email: 'budi');
    await tester.ensureVisible(find.text('Simpan Karyawan'));
    await tester.tap(find.text('Simpan Karyawan'));
    await tester.pump();

    expect(find.textContaining('Format email tidak valid'), findsOneWidget);
    expect(terkirim, isEmpty);
  });

  testWidgets('No. HP opsional dan memvalidasi format 08/628', (
    WidgetTester tester,
  ) async {
    final List<Map<String, dynamic>> terkirim = <Map<String, dynamic>>[];
    await tester.pumpWidget(
      MaterialApp(home: TambahKaryawanScreen(httpClient: _client(terkirim))),
    );
    await _settle(tester);

    await _isiWajib(tester);
    await tester.enterText(_field('No. HP (WhatsApp)'), '12345');
    await tester.ensureVisible(find.text('Simpan Karyawan'));
    await tester.tap(find.text('Simpan Karyawan'));
    await tester.pump();
    expect(find.text('No. HP harus diawali 08 atau 628'), findsOneWidget);
    expect(terkirim, isEmpty);
  });

  testWidgets('departemen mengikuti divisi yang dipilih', (
    WidgetTester tester,
  ) async {
    final http.Client client = MockClient((http.Request request) async {
      final String path = request.url.path;
      if (path.endsWith('/divisions.php')) {
        return http.Response(
          jsonEncode(<String, dynamic>{
            'data': <Map<String, dynamic>>[
              <String, dynamic>{'id': 1, 'name': 'Operasional'},
              <String, dynamic>{'id': 2, 'name': 'Keuangan'},
            ],
          }),
          200,
        );
      }
      if (path.endsWith('/departments.php')) {
        return http.Response(
          jsonEncode(<String, dynamic>{
            'data': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 10,
                'name': 'Produksi',
                'division_ids': <int>[1],
              },
              <String, dynamic>{
                'id': 11,
                'name': 'Akuntansi',
                'division_ids': <int>[2],
              },
            ],
          }),
          200,
        );
      }
      return http.Response('', 404);
    });

    await tester.pumpWidget(
      MaterialApp(home: TambahKaryawanScreen(httpClient: client)),
    );
    await _settle(tester);

    // Dropdown: 0 jenis kelamin, 1 divisi, 2 departemen.
    expect(
      tester
          .widget<DropdownButtonFormField<String>>(
            find.byType(DropdownButtonFormField<String>).at(2),
          )
          .onChanged,
      isNull,
    );

    await tester.ensureVisible(
      find.byType(DropdownButtonFormField<String>).at(1),
    );
    await tester.tap(find.byType(DropdownButtonFormField<String>).at(1));
    await _settle(tester);
    await tester.tap(find.text('Operasional').last);
    await _settle(tester);

    await tester.tap(find.byType(DropdownButtonFormField<String>).at(2));
    await _settle(tester);

    expect(find.text('Produksi'), findsWidgets);
    expect(find.text('Akuntansi'), findsNothing);
  });

  testWidgets('Simpan Karyawan mengirim data yang dibutuhkan ke backend', (
    WidgetTester tester,
  ) async {
    final List<Map<String, dynamic>> terkirim = <Map<String, dynamic>>[];
    await tester.pumpWidget(
      MaterialApp(home: TambahKaryawanScreen(httpClient: _client(terkirim))),
    );
    await _settle(tester);

    await _isiWajib(tester);
    await tester.enterText(_field('NIK'), '3201012345678901');

    await tester.ensureVisible(find.text('Simpan Karyawan'));
    await tester.tap(find.text('Simpan Karyawan'));
    await tester.pump();
    await tester.pump();

    expect(terkirim, hasLength(1));
    final Map<String, dynamic> body = terkirim.single;
    expect(body['first_name'], 'Budi');
    expect(body['last_name'], 'Santoso');
    expect(body['gender'], 'Male');
    expect(body['email'], 'budi@perusahaan.com');
    expect(body['user_name'], 'budi.s');
    expect(body['password'], 'rahasia123');
    expect(body['status'], '1');
    expect(body['mobile_no'], '');
    expect(body['nik'], '3201012345678901');
    for (final String removed in <String>[
      'posisi',
      'no_ktp',
      'npwp',
      'bpjs_kesehatan',
      'bpjs_ketenagakerjaan',
      'nama_bank',
      'no_rekening',
      'status_karyawan',
    ]) {
      expect(body.containsKey(removed), isFalse, reason: removed);
    }
  });
}

Future<void> _settle(WidgetTester tester, [int milliseconds = 400]) async {
  await tester.pump();
  await tester.pump(Duration(milliseconds: milliseconds));
}

Finder _field(String label) => find.descendant(
      of: find.widgetWithText(AppTextField, label.toUpperCase()),
      matching: find.byType(TextFormField),
    );

Future<void> _isiWajib(
  WidgetTester tester, {
  String email = 'budi@perusahaan.com',
}) async {
  await tester.enterText(_field('Nama Depan'), 'Budi');
  await tester.enterText(_field('Nama Belakang'), 'Santoso');
  await tester.enterText(_field('Email'), email);
  await tester.enterText(_field('Username (untuk Login)'), 'budi.s');
  await tester.enterText(_field('Password'), 'rahasia123');
  await tester.ensureVisible(
    find.byType(DropdownButtonFormField<String>).first,
  );
  await tester.tap(find.byType(DropdownButtonFormField<String>).first);
  await _settle(tester);
  await tester.tap(find.text('Laki-laki').last);
  await _settle(tester);
}

http.Client _client(List<Map<String, dynamic>> terkirim) {
  return MockClient((http.Request request) async {
    if (request.url.path.endsWith('/tambah_karyawan.php')) {
      terkirim.add(jsonDecode(request.body) as Map<String, dynamic>);
      return http.Response(
        jsonEncode(<String, dynamic>{'success': true, 'message': 'Berhasil'}),
        201,
      );
    }
    return http.Response('', 404);
  });
}
