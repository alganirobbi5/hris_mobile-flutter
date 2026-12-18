import 'package:flutter/material.dart';

/// Durasi dan kurva animasi yang dipakai konsisten di seluruh aplikasi.
class AppMotion {
  AppMotion._();

  static const Duration fast = Duration(milliseconds: 160);
  static const Duration normal = Duration(milliseconds: 240);
  static const Duration slow = Duration(milliseconds: 360);
  static const Curve curve = Curves.easeOutCubic;

  /// Animasi tetap dinonaktifkan bila pengguna mengaktifkan
  /// "reduce motion" di sistem.
  static bool reduced(BuildContext context) =>
      MediaQuery.maybeOf(context)?.disableAnimations ?? false;
}

/// Animasi masuk ringan: fade + naik sedikit, sekali jalan.
///
/// Memakai [TweenAnimationBuilder] (tanpa AnimationController sendiri) supaya
/// murah dipakai di banyak item list.
class FadeSlideIn extends StatelessWidget {
  const FadeSlideIn({
    super.key,
    required this.child,
    this.offset = 10,
    this.duration = AppMotion.normal,
  });

  final Widget child;
  final double offset;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    if (AppMotion.reduced(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: duration,
      curve: AppMotion.curve,
      child: child,
      builder: (BuildContext context, double t, Widget? child) {
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, offset * (1 - t)),
            child: child,
          ),
        );
      },
    );
  }
}
