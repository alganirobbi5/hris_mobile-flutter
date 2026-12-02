import 'dart:typed_data';

import 'package:share_plus/share_plus.dart';

Future<void> saveAndShareExcel(
  Uint8List bytes, {
  required String fileName,
  required String mimeType,
  String? subject,
  String? text,
}) async {
  await SharePlus.instance.share(
    ShareParams(
      files: <XFile>[XFile.fromData(bytes, name: fileName, mimeType: mimeType)],
      subject: subject,
      text: text,
    ),
  );
}
