import 'package:flutter_test/flutter_test.dart';

/// Menggantikan [WidgetTester.pumpAndSettle] untuk layar yang memiliki animasi
/// dekoratif berulang.
///
/// Selama masih ada frame terjadwal, frame dipompa hingga [max] tercapai.
/// Batas waktu mencegah animasi yang berulang terus menggantungkan test,
/// sementara test dengan animasi berhingga tetap menunggu sampai tenang.
Future<void> pumpHinggaTenang(
  WidgetTester tester, {
  Duration max = const Duration(seconds: 2),
  Duration step = const Duration(milliseconds: 100),
}) async {
  await tester.pump(step);
  int elapsed = step.inMilliseconds;
  while (tester.binding.hasScheduledFrame && elapsed < max.inMilliseconds) {
    await tester.pump(step);
    elapsed += step.inMilliseconds;
  }
}
