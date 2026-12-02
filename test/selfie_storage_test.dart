import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:hris_mobile/services/selfie_storage.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

class _FakePathProviderPlatform extends PathProviderPlatform {
  _FakePathProviderPlatform(this.basePath);

  final String basePath;

  @override
  Future<String?> getApplicationDocumentsPath() async => basePath;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory base;
  late PathProviderPlatform originalPlatform;

  setUp(() async {
    originalPlatform = PathProviderPlatform.instance;
    base = await Directory.systemTemp.createTemp('selfie_storage_');
    PathProviderPlatform.instance = _FakePathProviderPlatform(base.path);
  });

  tearDown(() async {
    PathProviderPlatform.instance = originalPlatform;
    if (base.existsSync()) {
      base.deleteSync(recursive: true);
    }
  });

  test('selfie disalin ke direktori privat sesuai tanggal dan jenis', () async {
    final File source = File('${base.path}${Platform.pathSeparator}source.jpg');
    await source.writeAsBytes(<int>[0xFF, 0xD8, 0xFF, 0xD9]);

    final String saved = await SelfieStorage.save(
      XFile(source.path),
      jenis: 'masuk',
      takenAt: DateTime(2026, 11, 24, 8, 2, 17),
    );

    expect(File(saved).existsSync(), isTrue);
    expect(saved, contains('selfies'));
    expect(saved, contains('2026-11-24'));
    expect(saved, contains('masuk'));
    expect(saved, endsWith('.jpg'));
  });

  test('nama file selfie berbeda untuk dua penyimpanan berturut-turut', () async {
    final File source = File('${base.path}${Platform.pathSeparator}source.png');
    await source.writeAsBytes(<int>[0x89, 0x50, 0x4E, 0x47]);

    final String first = await SelfieStorage.save(
      XFile(source.path),
      jenis: 'pulang',
      takenAt: DateTime(2026, 11, 24, 17, 2, 38),
    );
    final String second = await SelfieStorage.save(
      XFile(source.path),
      jenis: 'pulang',
      takenAt: DateTime(2026, 11, 24, 17, 2, 38),
    );

    expect(first, isNot(second));
    expect(File(first).existsSync(), isTrue);
    expect(File(second).existsSync(), isTrue);
    expect(second, endsWith('.png'));
  });
}
