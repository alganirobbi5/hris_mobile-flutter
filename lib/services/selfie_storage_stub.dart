import 'package:image_picker/image_picker.dart';

Future<String> saveSelfie(
  XFile photo, {
  required String jenis,
  DateTime? takenAt,
}) async {
  throw UnsupportedError('Penyimpanan selfie lokal tidak tersedia di platform ini');
}

Future<void> deleteSelfiePath(String path) async {}
