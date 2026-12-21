import 'package:flutter_test/flutter_test.dart';
import 'package:hris_mobile/utils/attachment_launcher.dart';

void main() {
  test('sumber kosong dan data URL tidak dibuka di browser', () async {
    expect(await bukaLampiranDiBrowser(''), isFalse);
    expect(
      await bukaLampiranDiBrowser('data:image/png;base64,AAAA'),
      isFalse,
    );
  });
}
