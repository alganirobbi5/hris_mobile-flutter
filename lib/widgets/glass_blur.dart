import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Efek blur kaca.
///
/// Di Android/iOS blur tetap dipakai. Di web, `BackdropFilter` sangat mahal
/// karena harus membaca ulang piksel di belakangnya setiap frame, sehingga
/// bisa membuat scroll terasa berat. Di web efek dilewati saja; tampilan tetap
/// "kaca" karena warnanya transparan berlapis.
class GlassBlur extends StatelessWidget {
  const GlassBlur({
    super.key,
    required this.child,
    this.sigma = 20,
  });

  final Widget child;
  final double sigma;

  @override
  Widget build(BuildContext context) {
    if (kIsWeb || sigma <= 0) return child;
    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
      child: child,
    );
  }
}
