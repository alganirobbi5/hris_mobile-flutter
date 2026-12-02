import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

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
