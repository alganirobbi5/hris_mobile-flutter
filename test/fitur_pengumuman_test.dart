import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hris_mobile/config/api_config.dart';
import 'package:hris_mobile/models/lampiran_pengumuman.dart';
import 'package:hris_mobile/services/app_session.dart';
import 'package:hris_mobile/services/pengumuman_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('nama file lampiran dibaca dari respons server', () {
    final PengumumanItem item = PengumumanItem.fromJson(<String, dynamic>{
      'id': 7,
      'judul': 'Libur',
      'isi': 'Libur nasional',
      'tanggal': '2026-11-30 10:00:00',
      'attachment': 'data:image/png;base64,iVBORw0KGgo=',
      'nama_file': 'pengumuman-libur.png',
      'announcement_number': 'NO. 001/HRD/XI/2026',
      'created_by': 'Budi HR',
      'created_by_role': 'hr',
      'created_by_nama': 'Budi Santoso',
    });

    expect(item.nomor, 'NO. 001/HRD/XI/2026');
    expect(item.pembuat, 'Budi HR');
    expect(item.pembuatLabel, 'hr/Budi Santoso');
    expect(item.pembuatTampil, 'Budi Santoso');
    expect(item.namaLampiran, 'pengumuman-libur.png');
    expect(PengumumanItem.batasTampilUtama, 10);

    final LampiranPengumuman? lampiran = LampiranPengumuman.fromJsonValue(
      item.lampiran,
      namaFileFallback: item.namaLampiran,
    );
    expect(lampiran, isNotNull);
    expect(lampiran!.namaFile, 'pengumuman-libur.png');
    expect(lampiran.isImage, isTrue);
    expect(lampiran.isVideo, isFalse);
  });

  test('lampiran array JSON dari server dibaca semua', () {
    final String raw = jsonEncode(<dynamic>[
      <String, dynamic>{
        'url': 'https://hris.deswaintegragroup.id/HRM/uploads/pengumuman/foto.png',
        'path': 'uploads/pengumuman/foto.png',
        'namaFile': 'foto.png',
        'mime': 'image/png',
        'has_attachment': true,
      },
      <String, dynamic>{
        'url': 'https://hris.deswaintegragroup.id/HRM/uploads/pengumuman/video.mp4',
        'path': 'uploads/pengumuman/video.mp4',
        'namaFile': 'video.mp4',
        'mime': 'video/mp4',
        'has_attachment': true,
      },
    ]);
    final List<LampiranPengumuman> items =
        LampiranPengumuman.listFromJsonValue(raw);
    expect(items.length, 2);
    expect(items[0].isImage, isTrue);
    expect(items[1].isVideo, isTrue);
    expect(items[0].resolvedUrl, isNotNull);
  });

  test('lampiran tanpa pratinjau tetap dikenali sebagai lampiran', () {
    final LampiranPengumuman? item = LampiranPengumuman.fromJsonValue(
      <String, dynamic>{
        'namaFile': 'laporan-besar.png',
        'mime': 'image/png',
        'preview_unavailable': true,
        'has_attachment': true,
      },
    );
    expect(item, isNotNull);
    expect(item!.namaFile, 'laporan-besar.png');
  });

  test('path lampiran relatif diresolve ke endpoint file proxy', () {
    final String resolved =
        ApiConfig.resolveFileUrl('uploads/pengumuman/foto.png');
    expect(resolved, contains('lampiran_file.php?path='));
    expect(resolved, contains('uploads%2Fpengumuman%2Ffoto.png'));
    expect(LampiranPengumuman.mimeDariNama('panduan.svg'), 'image/svg+xml');
    final String proxy = ApiConfig.lampiranProxyUrl(
      'uploads/pengumuman/foto.png',
    );
    expect(proxy, contains('lampiran_file.php?path='));
    expect(proxy, contains('uploads%2Fpengumuman%2Ffoto.png'));
  });

  test('nomor pengumuman punya fallback dari id', () {
    final PengumumanItem item = PengumumanItem.fromJson(<String, dynamic>{
      'id': 7,
      'judul': 'Libur',
      'isi': 'Libur nasional',
    });
    expect(item.nomor, 'NO. 007/HRD');
  });

  test('video dikenali sebagai lampiran video', () {
    final LampiranPengumuman lampiran = LampiranPengumuman(
      dataUrl: 'data:video/mp4;base64,AAAA',
      namaFile: 'sosialisasi.mp4',
      mime: 'video/mp4',
    );
    expect(lampiran.isVideo, isTrue);
    expect(lampiran.isImage, isFalse);
  });

  test('service pengumuman mem-parsing daftar dan nama file', () async {
    AppSession.token = 'token-test';
    final http.Client client = MockClient((http.Request request) async {
      return http.Response(
        jsonEncode(<String, dynamic>{
          'data': <dynamic>[
            <String, dynamic>{
              'id': 1,
              'title': 'Pengumuman 1',
              'message': 'Isi 1',
              'created_at': '2026-11-30 08:00:00',
              'attachment': 'data:application/pdf;base64,AAAA',
              'nama_file': 'dokumen.pdf',
            },
          ],
        }),
        200,
      );
    });

    final List<PengumumanItem> hasil =
        await PengumumanService.fetch(client: client);
    expect(hasil.length, 1);
    expect(hasil.first.judul, 'Pengumuman 1');
    expect(hasil.first.namaLampiran, 'dokumen.pdf');
  });
}
