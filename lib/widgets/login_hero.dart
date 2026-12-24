import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../config/avatar_catalog.dart';

/// Bagian atas halaman login: logo Dignity dikelilingi avatar tim.
class LoginHero extends StatefulWidget {
  const LoginHero({super.key});

  @override
  State<LoginHero> createState() => _LoginHeroState();
}

class _LoginHeroState extends State<LoginHero>
    with SingleTickerProviderStateMixin {
  late final AnimationController _gerak = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 6),
  );

  /// Avatar, posisi terhadap pusat (dalam jari-jari), dan ukuran relatif.
  static const List<(int, Offset, double)> _tim = <(int, Offset, double)>[
    (7, Offset(-0.98, -0.36), 0.50),
    (2, Offset(0.92, -0.50), 0.43),
    (5, Offset(1.06, 0.50), 0.51),
    (4, Offset(-1.04, 0.56), 0.42),
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _gerak.stop();
    } else if (!_gerak.isAnimating) {
      _gerak.repeat();
    }
  }

  @override
  void dispose() {
    _gerak.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: const LoginBackgroundPainter(),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints c) {
          final double atas = MediaQuery.paddingOf(context).top;
          final double tinggi = c.maxHeight - atas;
          final Offset pusat = Offset(c.maxWidth / 2, atas + tinggi / 2);
          final double r = math.min(tinggi * 0.42, c.maxWidth * 0.34);
          final double logo = r * 0.88;
          return ClipRect(
            child: Stack(
              children: <Widget>[
                Positioned.fill(
                  child: CustomPaint(painter: _OrbitPainter(pusat, r)),
                ),
                for (final (int i, (int, Offset, double) t) in _tim.indexed)
                  _avatar(i, t, pusat, r),
                Positioned(
                  left: pusat.dx - logo / 2,
                  top: pusat.dy - logo / 2,
                  width: logo,
                  height: logo,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: <Color>[Colors.white, Color(0xFFEEF0FF)],
                      ),
                      borderRadius: BorderRadius.circular(logo * 0.32),
                      boxShadow: const <BoxShadow>[
                        BoxShadow(
                          color: Color(0x731A1466),
                          blurRadius: 34,
                          spreadRadius: -8,
                          offset: Offset(0, 20),
                        ),
                      ],
                    ),
                    child: Padding(
                      padding: EdgeInsets.all(logo * 0.17),
                      child: Image.asset(
                        'assets/logo/dignity-mark.png',
                        semanticLabel: 'Logo Dignity HRIS',
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _avatar(int i, (int, Offset, double) t, Offset pusat, double r) {
    final (int nomor, Offset arah, double besar) = t;
    final double sisi = r * besar;
    return AnimatedBuilder(
      animation: _gerak,
      builder: (BuildContext context, Widget? child) {
        final double ayun =
            math.sin(_gerak.value * 2 * math.pi + i * math.pi / 2) * 5;
        return Positioned(
          left: pusat.dx + arah.dx * r - sisi / 2,
          top: pusat.dy + arah.dy * r - sisi / 2 + ayun,
          width: sisi,
          height: sisi,
          child: child!,
        );
      },
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.all(3),
          decoration: const BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: Color(0x591A1466),
                blurRadius: 18,
                spreadRadius: -4,
                offset: Offset(0, 10),
              ),
            ],
          ),
          child: ClipOval(
            child: Image.asset(
              ProfileAvatarCatalog.all[nomor].assetPath,
              fit: BoxFit.cover,
            ),
          ),
        ),
      ),
    );
  }
}

/// Latar ungu-biru dengan cahaya lembut, dipakai login dan loading.
class LoginBackgroundPainter extends CustomPainter {
  const LoginBackgroundPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final Rect area = Offset.zero & size;
    canvas.drawRect(
      area,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            Color(0xFF6C4DFF),
            Color(0xFF5B4CFF),
            Color(0xFF3B82F6),
          ],
          stops: <double>[0, 0.45, 1],
        ).createShader(area),
    );
    canvas.save();
    canvas.clipRect(area);
    for (final (Offset p, double besar, Color warna)
        in <(Offset, double, Color)>[
      (const Offset(0.02, 0.12), 0.75, const Color(0xCCB65CFF)),
      (const Offset(1.0, 0.72), 0.70, const Color(0xB327C4FF)),
      (const Offset(0.80, -0.06), 0.42, const Color(0x99FFB02E)),
    ]) {
      final Rect cahaya = Rect.fromCircle(
        center: Offset(p.dx * size.width, p.dy * size.height),
        radius: besar * math.min(size.longestSide * 0.62, size.width),
      );
      canvas.drawRect(
        cahaya,
        Paint()
          ..shader = RadialGradient(
            colors: <Color>[warna, warna.withValues(alpha: 0)],
          ).createShader(cahaya),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(LoginBackgroundPainter oldDelegate) => false;
}

class _OrbitPainter extends CustomPainter {
  const _OrbitPainter(this.pusat, this.r);

  final Offset pusat;
  final double r;

  @override
  void paint(Canvas canvas, Size size) {
    for (final (double besar, double alpha) in <(double, double)>[
      (0.66, 0.34),
      (1.06, 0.22),
      (1.5, 0.12),
    ]) {
      canvas.drawCircle(
        pusat,
        r * besar,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = Colors.white.withValues(alpha: alpha),
      );
    }
  }

  @override
  bool shouldRepaint(_OrbitPainter old) => old.pusat != pusat || old.r != r;
}
