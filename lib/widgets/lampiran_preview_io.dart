import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:video_player/video_player.dart';

Future<void> shareLampiran(
  Uint8List bytes,
  String name, {
  String? text,
  String? mime,
}) async {
  final Directory dir = await getTemporaryDirectory();
  final File file = File('${dir.path}/$name');
  await file.writeAsBytes(bytes, flush: true);
  await SharePlus.instance.share(
    ShareParams(files: <XFile>[XFile(file.path, mimeType: mime)], text: text),
  );
}

Future<VideoPlayerController> buatControllerVideo({
  String? url,
  Uint8List? bytes,
  required String namaFile,
}) async {
  if (bytes != null && bytes.isNotEmpty) {
    final Directory dir = await getTemporaryDirectory();
    final String aman = namaFile.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final File file = File(
      '${dir.path}/hris_video_${DateTime.now().microsecondsSinceEpoch}_$aman',
    );
    await file.writeAsBytes(bytes, flush: true);
    return VideoPlayerController.file(file);
  }
  return VideoPlayerController.networkUrl(Uri.parse(url!));
}

Future<String?> simpanLampiranBytes(
  Uint8List bytes,
  String name, {
  String? mime,
}) async {
  await shareLampiran(bytes, name, mime: mime);
  return name;
}

String _namaDownloadUnik(String dirPath, String name) {
  final File f = File('$dirPath/$name');
  if (!f.existsSync()) return name;
  final int dot = name.lastIndexOf('.');
  final String base = dot > 0 ? name.substring(0, dot) : name;
  final String ext = dot > 0 ? name.substring(dot) : '';
  final String ts = DateTime.now().millisecondsSinceEpoch.toString();
  return '${base}_$ts$ext';
}

Future<String?> unduhLampiranBytes(
  Uint8List bytes,
  String name, {
  String? mime,
}) async {
  Directory? baseDir;
  try {
    baseDir = await getDownloadsDirectory();
  } catch (_) {}
  baseDir ??= await getApplicationDocumentsDirectory();
  if (!await baseDir.exists()) {
    await baseDir.create(recursive: true);
  }
  final String safeName = _namaDownloadUnik(baseDir.path, name);
  final File file = File('${baseDir.path}/$safeName');
  await file.writeAsBytes(bytes, flush: true);
  return file.path;
}

Future<String> uriSementara(
  Uint8List bytes,
  String name, {
  String? mime,
}) async {
  final Directory dir = await getTemporaryDirectory();
  final File file = File('${dir.path}/$name');
  await file.writeAsBytes(bytes, flush: true);
  return Uri.file(file.path).toString();
}
