import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

Future<void> saveAndShareExcel(
  Uint8List bytes, {
  required String fileName,
  required String mimeType,
  String? subject,
  String? text,
}) async {
  final Directory dir = await getTemporaryDirectory();
  final File file = File('${dir.path}/$fileName');
  await file.writeAsBytes(bytes, flush: true);
  await SharePlus.instance.share(
    ShareParams(
      files: <XFile>[XFile(file.path, mimeType: mimeType)],
      subject: subject,
      text: text,
    ),
  );
}
