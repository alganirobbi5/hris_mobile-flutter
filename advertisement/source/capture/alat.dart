// Alat bantu rekaman: menjalankan layar aplikasi yang asli dan menyimpan
// hasilnya sebagai gambar atau deretan frame 30 fps.
// ignore_for_file: avoid_print, invalid_use_of_visible_for_testing_member
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:hris_mobile/config/api_config.dart';
import 'package:hris_mobile/services/app_session.dart';
import 'package:hris_mobile/theme/app_theme.dart';
import 'package:http/http.dart' as http;
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

const double lebar = 390, tinggi = 844, skala = 3;
final String keluaran = Platform.environment['KELUARAN']!;
final GlobalKey kunci = GlobalKey();

Future<void> muatFont() async {
  const String f = 'D:/Development/flutter/bin/cache/artifacts/material_fonts';
  final Map<String, List<String>> daftar = <String, List<String>>{
    // Teks tanpa nama font memakai font bawaan sistem; di HP Android itu Roboto.
    for (final String n in <String>['Roboto', 'sans-serif', 'Segoe UI', 'Arial', 'FlutterTest'])
      n: <String>[
        '$f/Roboto-Regular.ttf', '$f/Roboto-Medium.ttf', '$f/Roboto-Bold.ttf', '$f/Roboto-Black.ttf',
      ],
    'MaterialIcons': <String>['$f/MaterialIcons-Regular.otf'],
    'Emoji': <String>['C:/Windows/Fonts/seguiemj.ttf'],
  };
  for (final MapEntry<String, List<String>> e in daftar.entries) {
    final FontLoader l = FontLoader(e.key);
    for (final String p in e.value) {
      l.addFont(File(p).readAsBytes().then((Uint8List b) => ByteData.view(b.buffer)));
    }
    await l.load();
  }
}

Future<void> masuk(String user) async {
  final http.Response r = await http.post(ApiConfig.uri('login.php'),
      headers: <String, String>{'Content-Type': 'application/json'},
      body: jsonEncode(<String, String>{
        'username': user, 'password': Platform.environment['SANDI_UJI']!, 'company_code': 'DGN-2026',
      }));
  await AppSession.clear();
  SharedPreferences.setMockInitialValues(<String, Object>{});
  await AppSession.setFromLogin(jsonDecode(r.body) as Map<String, dynamic>);
}

Position posisi(double lat, double lng) => Position(
    latitude: lat, longitude: lng, timestamp: DateTime.now(), accuracy: 8,
    altitude: 0, altitudeAccuracy: 0, heading: 0, headingAccuracy: 0, speed: 0, speedAccuracy: 0);

Future<void> pasang(WidgetTester t, Widget layar, {double h = tinggi, double atas = 38, double bawah = 0}) async {
  t.view.physicalSize = Size(lebar * skala, h * skala);
  t.view.devicePixelRatio = skala;
  t.view.padding = FakeViewPadding(top: atas * skala, bottom: bawah * skala);
  t.view.viewPadding = FakeViewPadding(top: atas * skala, bottom: bawah * skala);
  addTearDown(t.view.reset);
  await t.pumpWidget(RepaintBoundary(
      key: kunci,
      child: MaterialApp(debugShowCheckedModeBanner: false, theme: tema, home: layar)));
}

/// Tema aplikasi apa adanya, hanya ditambah font cadangan untuk emoji.
final ThemeData tema = AppTheme.light.copyWith(
    textTheme: AppTheme.light.textTheme.apply(fontFamilyFallback: const <String>['Emoji']));

/// Beri waktu nyata untuk jaringan, lalu majukan waktu animasi.
Future<void> tunggu(WidgetTester t, {int kali = 12, int nyata = 120, int animasi = 100}) async {
  for (int i = 0; i < kali; i++) {
    await t.runAsync(() => Future<void>.delayed(Duration(milliseconds: nyata)));
    await t.pump(Duration(milliseconds: animasi));
  }
}

Future<ui.Image> _gambar() =>
    (kunci.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: skala);

Future<void> foto(WidgetTester t, String nama) => t.runAsync(() async {
      final ui.Image im = await _gambar();
      final ByteData? b = await im.toByteData(format: ui.ImageByteFormat.png);
      File('$keluaran/$nama.png').writeAsBytesSync(b!.buffer.asUint8List());
      im.dispose();
    });

/// Merekam tepat 30 fps: waktu aplikasi dimajukan 1/30 detik per frame.
Future<void> rekam(WidgetTester t, String nama, int frame,
    {Future<void> Function(int i)? tiap, int mulai = 0}) async {
  final Directory d = Directory('$keluaran/$nama')..createSync(recursive: true);
  late Process ff;
  final int w = (lebar * skala).round(), h = (t.view.physicalSize.height).round();
  await t.runAsync(() async {
    ff = await Process.start('ffmpeg', <String>[
      '-v', 'error', '-y', '-f', 'rawvideo', '-pix_fmt', 'rgba', '-s', '${w}x$h', '-r', '30', '-i', '-',
      '-pix_fmt', 'yuvj444p', '-q:v', '2', '-start_number', '$mulai', '${d.path}/%04d.jpg',
    ]);
    ff.stderr.transform(utf8.decoder).listen(print);
  });
  int mikro = 0;
  for (int i = 0; i < frame; i++) {
    if (tiap != null) await tiap(i);
    final int m = ((i + 1) * 1000000 / 30).round();
    await t.pump(Duration(microseconds: m - mikro));
    mikro = m;
    await t.runAsync(() async {
      final ui.Image im = await _gambar();
      final ByteData? b = await im.toByteData();
      ff.stdin.add(b!.buffer.asUint8List());
      await ff.stdin.flush();
      im.dispose();
    });
  }
  await t.runAsync(() async {
    await ff.stdin.close();
    await ff.exitCode;
  });
}

void rekaman(String nama, Future<void> Function(WidgetTester t) isi) {
  final List<String> pilih = (Platform.environment['PILIH'] ?? '').split(',');
  if (pilih.first.isNotEmpty && !pilih.contains(nama)) return;
  testWidgets(nama, (WidgetTester t) async {
    HttpOverrides.global = null;
    debugDisableShadows = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('flutter.baseflow.com/geolocator'),
        (MethodCall c) async => c.method == 'checkPermission' ? 3 : true);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await t.runAsync(() async {
      await muatFont();
      await initializeDateFormatting('id_ID');
    });
    final void Function(FlutterErrorDetails)? lama = FlutterError.onError;
    FlutterError.onError = (FlutterErrorDetails d) => print('! $nama ${d.exceptionAsString().split('\n').first}');
    try {
      await isi(t);
    } finally {
      await t.pumpWidget(const SizedBox());
      for (int i = 0; i < 3; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 250)));
        await t.pump(const Duration(seconds: 40));
      }
      FlutterError.onError = lama;
      debugDisableShadows = true;
    }
  }, timeout: const Timeout(Duration(minutes: 8)));
}
