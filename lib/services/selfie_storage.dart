import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'selfie_storage_stub.dart'
    if (dart.library.io) 'selfie_storage_io.dart' as impl;

class SelfieStorage {
  const SelfieStorage._();

  static Future<String> save(
    XFile photo, {
    required String jenis,
    DateTime? takenAt,
  }) async {
    if (kIsWeb) {
      throw UnsupportedError('Penyimpanan selfie lokal tidak tersedia di web');
    }
    return impl.saveSelfie(photo, jenis: jenis, takenAt: takenAt);
  }

  static Future<void> deletePath(String path) async {
    if (kIsWeb) return;
    await impl.deleteSelfiePath(path);
  }
}
