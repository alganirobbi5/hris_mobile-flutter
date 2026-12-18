import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Efek blur kaca.
///
/// Di Android/iOS blur tetap dipakai. Di web, `BackdropFilter` sangat mahal
/// karena harus membaca ulang piksel di belakangnya setiap frame, sehingga
/// bisa membuat scroll terasa berat. Karena itu di web efek dilewati secara
/// default; widget tertentu (mis. navbar bawah) bisa memintanya lewat
/// [blurOnWeb] bila memang perlu tampilan kaca.
class GlassBlur extends StatelessWidget {
  const GlassBlur({
    super.key,
    required this.child,
    this.sigma = 20,
    this.blurOnWeb = false,
  });

  final Widget child;
  final double sigma;

  /// Tetap memakai [BackdropFilter] di web. Default false demi performa.
  final bool blurOnWeb;

  @override
  Widget build(BuildContext context) {
    if (sigma <= 0 || (kIsWeb && !blurOnWeb)) return child;
    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
      child: child,
    );
  }
}
