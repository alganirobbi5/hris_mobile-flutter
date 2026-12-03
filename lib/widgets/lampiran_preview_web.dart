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
    throw const FormatException('Video tersimpan sebagai data tidak dapat diputar di web');
  }
  return VideoPlayerController.networkUrl(Uri.parse(url!));
}
