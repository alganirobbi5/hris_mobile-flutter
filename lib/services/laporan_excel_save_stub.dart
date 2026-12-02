import 'dart:typed_data';

Future<void> saveAndShareExcel(
  Uint8List bytes, {
  required String fileName,
  required String mimeType,
  String? subject,
  String? text,
}) async {
  throw UnsupportedError('Export Excel tidak didukung di platform ini');
}
