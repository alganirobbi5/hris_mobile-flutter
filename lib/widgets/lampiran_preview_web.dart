// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;
import 'dart:typed_data';

import 'package:share_plus/share_plus.dart';
import 'package:video_player/video_player.dart';

Future<void> shareLampiran(
  Uint8List bytes,
  String name, {
  String? text,
  String? mime,
}) async {
  await SharePlus.instance.share(
    ShareParams(
      files: <XFile>[XFile.fromData(bytes, name: name, mimeType: mime)],
      text: text,
    ),
  );
}

Future<VideoPlayerController> buatControllerVideo({
  String? url,
  Uint8List? bytes,
  required String namaFile,
}) async {
  if (bytes != null && bytes.isNotEmpty) {
    final String ext = namaFile.toLowerCase().split('.').last;
    String mime = 'video/mp4';
    if (ext == 'webm') {
      mime = 'video/webm';
    } else if (ext == 'mov') {
      mime = 'video/quicktime';
    } else if (ext == 'ogv' || ext == 'ogg') {
      mime = 'video/ogg';
    }
    final html.Blob blob = html.Blob(<dynamic>[bytes], mime);
    final String objectUrl = html.Url.createObjectUrlFromBlob(blob);
    return VideoPlayerController.networkUrl(Uri.parse(objectUrl));
  }
  return VideoPlayerController.networkUrl(Uri.parse(url!));
}

Future<String?> simpanLampiranBytes(
  Uint8List bytes,
  String name, {
  String? mime,
}) async {
  final String type = (mime == null || mime.isEmpty) ? 'application/octet-stream' : mime;
  await SharePlus.instance.share(
    ShareParams(
      files: <XFile>[XFile.fromData(bytes, name: name, mimeType: type)],
    ),
  );
  return name;
}

Future<String?> unduhLampiranBytes(
  Uint8List bytes,
  String name, {
  String? mime,
}) async {
  final String type = (mime == null || mime.isEmpty) ? 'application/octet-stream' : mime;
  final html.Blob blob = html.Blob(<dynamic>[bytes], type);
  final String url = html.Url.createObjectUrlFromBlob(blob);
  final html.AnchorElement anchor = html.AnchorElement(href: url)
    ..download = name
    ..style.display = 'none';
  html.document.body?.children.add(anchor);
  anchor.click();
  anchor.remove();
  html.Url.revokeObjectUrl(url);
  return name;
}

Future<String> uriSementara(
  Uint8List bytes,
  String name, {
  String? mime,
}) async {
  final String type = (mime == null || mime.isEmpty) ? 'application/octet-stream' : mime;
  return Uri.dataFromBytes(bytes, mimeType: type).toString();
}



