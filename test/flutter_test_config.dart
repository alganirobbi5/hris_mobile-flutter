import 'dart:async';

import 'package:intl/date_symbol_data_local.dart';

/// Dijalankan sekali sebelum seluruh test: inisialisasi locale yang dipakai
/// layar aplikasi (DateFormat dengan locale id_ID).
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  await initializeDateFormatting('id_ID', null);
  await testMain();
}
