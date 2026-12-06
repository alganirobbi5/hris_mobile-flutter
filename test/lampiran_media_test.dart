import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hris_mobile/config/api_config.dart';
import 'package:hris_mobile/models/lampiran_pengumuman.dart';
import 'package:hris_mobile/services/app_session.dart';
import 'package:hris_mobile/widgets/lampiran_preview.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  const List<int> pngBytes = <int>[
    137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82,
  ];

  setUp(() {
    AppSession.token = null;
  });

  test('lampiran remote diambil sebagai byte asli dengan header Bearer', () async {
    AppSession.token = 'token-test';
    http.Request? requestDiterima;
    final http.Client client = MockClient((http.Request request) async {
      requestDiterima = request;
      return http.Response.bytes(
        pngBytes,
        200,
        headers: <String, String>{'content-type': 'image/png'},
      );
    });
    final LampiranPengumuman lampiran = LampiranPengumuman(
      namaFile: 'Screenshot_2026.png',
      mime: 'image/png',
      url: 'https://hris.deswaintegragroup.id/HRM/uploads/pengumuman/foto.png',
    );

    final Uint8List? bytes =
        await LampiranPreview.muatBytes(lampiran, client: client);

    expect(bytes, isNotNull);
    expect(bytes, Uint8List.fromList(pngBytes));
    expect(requestDiterima, isNotNull);
    expect(
      requestDiterima!.url.toString(),
      contains('lampiran_file.php?path='),
    );
    expect(
      requestDiterima!.url.toString(),
      contains('uploads%2Fpengumuman%2Ffoto.png'),
    );
    expect(requestDiterima!.headers['Authorization'], 'Bearer token-test');
    expect(requestDiterima!.headers['X-Authorization'], 'Bearer token-test');
  });

  test('data URL dibaca langsung tanpa request jaringan', () async {
    int jumlahRequest = 0;
    final http.Client client = MockClient((http.Request request) async {
      jumlahRequest++;
      return http.Response('', 500);
    });
    final LampiranPengumuman lampiran = LampiranPengumuman(
      dataUrl: 'data:image/png;base64,${base64Encode(pngBytes)}',
      namaFile: 'foto.png',
      mime: 'image/png',
      url: 'https://example.com/HRM/uploads/foto.png',
    );

    final Uint8List? bytes =
        await LampiranPreview.muatBytes(lampiran, client: client);

    expect(bytes, Uint8List.fromList(pngBytes));
    expect(jumlahRequest, 0);
  });

  test('mime octet-stream dari server dibaca dari ekstensi nama file', () {
    final LampiranPengumuman? lampiran = LampiranPengumuman.fromJsonValue(
      <String, dynamic>{
        'url': 'uploads/pengumuman/Screenshot_2026.jpg',
        'namaFile': 'Screenshot_2026.jpg',
        'mime': 'application/octet-stream',
      },
    );
    expect(lampiran, isNotNull);
    expect(lampiran!.isImage, isTrue);
    expect(lampiran.isVideo, isFalse);
    expect(lampiran.ekstensi, 'jpg');
  });

  test('file_mime dari server dikenali sebagai video', () {
    final LampiranPengumuman? lampiran = LampiranPengumuman.fromJsonValue(
      <String, dynamic>{
        'url': 'uploads/performance/sosialisasi.mp4',
        'namaFile': 'sosialisasi.mp4',
        'file_mime': 'video/mp4',
      },
    );
    expect(lampiran, isNotNull);
    expect(lampiran!.isVideo, isTrue);
    expect(lampiran.previewUrl(), contains('lampiran_file.php?path='));
  });

  test('fileUrl proxy memakai base URL aktif', () {
    final String url = ApiConfig.lampiranProxyUrl(
      'uploads/slip_gaji/gaji.pdf',
    );
    expect(url, contains('/HRM/src/api/lampiran_file.php'));
    expect(url, contains('path='));
    expect(Uri.parse(url).queryParameters['path'], 'uploads/slip_gaji/gaji.pdf');
  });
}
