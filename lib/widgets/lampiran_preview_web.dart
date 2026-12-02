import 'dart:typed_data';

import 'package:share_plus/share_plus.dart';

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
