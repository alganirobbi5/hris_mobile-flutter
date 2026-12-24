import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Latar gradient bercorak orbit dan gelombang untuk bagian atas profil.
class ProfileHero extends StatelessWidget {
  const ProfileHero({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(16, 22, 16, 34),
    this.borderRadius = BorderRadius.zero,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: borderRadius,
      child: DecoratedBox(
        decoration: const BoxDecoration(gradient: AppColors.primaryGradient),
        child: CustomPaint(
          painter: const _CorakPainter(),
          child: Container(
            width: double.infinity,
            padding: padding,
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Label kecil transparan di atas [ProfileHero].
class ProfileHeroChip extends StatelessWidget {
  const ProfileHeroChip({super.key, required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 13, color: Colors.white),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Judul bagian profil dengan garis aksen gradient.
class ProfileSectionTitle extends StatelessWidget {
  const ProfileSectionTitle(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Container(
          width: 4,
          height: 15,
          decoration: BoxDecoration(
            gradient: AppColors.primaryGradient,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}

class _CorakPainter extends CustomPainter {
  const _CorakPainter();

  @override
  void paint(Canvas canvas, Size size) {
    Paint isi(double alpha) =>
        Paint()..color = Colors.white.withValues(alpha: alpha);
    final Paint garis = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = Colors.white.withValues(alpha: 0.16);

    // Orbit mengelilingi foto profil.
    final Offset pusat = Offset(size.width / 2, 70);
    for (final double r in <double>[78, 116, 158]) {
      canvas.drawCircle(pusat, r, garis);
    }
    for (final (double r, double sudut, double besar)
        in <(double, double, double)>[
      (78, -0.5, 4),
      (116, 2.75, 5.5),
      (158, 0.32, 4.5),
    ]) {
      canvas.drawCircle(
        pusat + Offset(math.cos(sudut) * r, math.sin(sudut) * r),
        besar,
        isi(0.55),
      );
    }

    canvas.drawCircle(Offset(size.width + 6, -4), 74, isi(0.09));
    canvas.drawCircle(Offset(-14, size.height * 0.62), 56, isi(0.08));

    // Gelombang di sisi bawah.
    for (final (double tinggi, double alpha) in <(double, double)>[
      (34, 0.10),
      (20, 0.14),
    ]) {
      final double y = size.height - tinggi;
      canvas.drawPath(
        Path()
          ..moveTo(0, y)
          ..cubicTo(size.width * 0.3, y - tinggi, size.width * 0.6,
              y + tinggi, size.width, y - 6)
          ..lineTo(size.width, size.height)
          ..lineTo(0, size.height)
          ..close(),
        isi(alpha),
      );
    }
  }

  @override
  bool shouldRepaint(_CorakPainter oldDelegate) => false;
}
