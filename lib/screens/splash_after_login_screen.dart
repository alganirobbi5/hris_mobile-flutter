import 'dart:async';

import 'package:flutter/material.dart';

import '../services/app_session.dart';
import '../services/company_profile.dart';
import '../theme/app_theme.dart';
import 'main_screen.dart';

class SplashAfterLoginScreen extends StatefulWidget {
  const SplashAfterLoginScreen({super.key});

  @override
  State<SplashAfterLoginScreen> createState() =>
      _SplashAfterLoginScreenState();
}

class _SplashAfterLoginScreenState extends State<SplashAfterLoginScreen>
    with TickerProviderStateMixin {
  late final AnimationController _entrance;
  late final AnimationController _loop;
  Timer? _navigateTimer;

  String get _companyName {
    final String name = AppSession.getCompanyName()?.trim() ??
        CompanyProfile.current.name.trim();
    return name.isEmpty ? 'HRIS Dignity' : name;
  }

  @override
  void initState() {
    super.initState();
    _entrance = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..forward();
    _loop = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat();

    _navigateTimer = Timer(const Duration(milliseconds: 3000), () {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(builder: (_) => const MainScreen()),
      );
    });
  }

  @override
  void dispose() {
    _navigateTimer?.cancel();
    _entrance.dispose();
    _loop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[
              Color(0xFF0B1220),
              Color(0xFF1E1B4B),
              Color(0xFF4C1D95),
            ],
            stops: <double>[0, 0.55, 1],
          ),
        ),
        child: Stack(
          children: <Widget>[
            const Positioned.fill(child: CustomPaint(painter: _CorporatePatternPainter())),
            SafeArea(
              child: AnimatedBuilder(
                animation: Listenable.merge(<Listenable>[_entrance, _loop]),
                builder: (BuildContext context, Widget? child) {
                  final double t =
                      Curves.easeOutCubic.transform(_entrance.value);
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(28, 24, 28, 24),
                    child: Column(
                      children: <Widget>[
                        const Spacer(flex: 3),
                        Opacity(
                          opacity: 0.2 + t * 0.8,
                          child: Transform.translate(
                            offset: Offset(0, (1 - t) * 22),
                            child: _buildLogo(),
                          ),
                        ),
                        const SizedBox(height: 30),
                        Opacity(
                          opacity: 0.2 + t * 0.8,
                          child: Transform.translate(
                            offset: Offset(0, (1 - t) * 16),
                            child: Column(
                              children: <Widget>[
                                Text(
                                  _companyName,
                                  textAlign: TextAlign.center,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 25,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.4,
                                    height: 1.2,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.08),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: Colors.white.withValues(alpha: 0.18),
                                    ),
                                  ),
                                  child: const Text(
                                    'HRIS DIGNITY',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 2.6,
                                      color: Colors.white70,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 30),
                        SizedBox(
                          width: 200,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: Container(
                              height: 4,
                              color: Colors.white.withValues(alpha: 0.12),
                              child: ShimmerLine(
                                controller: _loop,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Menyiapkan workspace Anda',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Colors.white70,
                          ),
                        ),
                        const SizedBox(height: 5),
                        const Text(
                          'Memuat data perusahaan dan hak akses',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.white38,
                          ),
                        ),
                        const Spacer(flex: 4),
                        Opacity(
                          opacity: t,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: <Widget>[
                              const Icon(
                                Icons.shield_outlined,
                                size: 13,
                                color: Colors.white54,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Koneksi aman',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white.withValues(alpha: 0.54),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Container(
                                width: 3,
                                height: 3,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.35),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(
                                'HRIS Dignity',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: Colors.white.withValues(alpha: 0.45),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLogo() {
    return SizedBox(
      width: 142,
      height: 142,
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          Container(
            width: 116,
            height: 116,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: AppColors.primaryGradient,
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.42),
                  blurRadius: 42,
                  offset: const Offset(0, 16),
                ),
              ],
            ),
            child: const Icon(
              Icons.badge_rounded,
              size: 50,
              color: Colors.white,
            ),
          ),
          Positioned.fill(
            child: RotationTransition(
              turns: _loop,
              child: CustomPaint(painter: const _OrbitPainter()),
            ),
          ),
        ],
      ),
    );
  }
}

class ShimmerLine extends StatelessWidget {
  const ShimmerLine({
    super.key,
    required this.controller,
    this.color = AppColors.primary,
  });

  final AnimationController controller;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (BuildContext context, Widget? child) {
        final double value = controller.value;
        return Transform.translate(
          offset: Offset(-120 + value * 300, 0),
          child: Container(
            width: 110,
            height: 4,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: <Color>[
                  Colors.transparent,
                  color.withValues(alpha: 0.95),
                  Colors.transparent,
                ],
              ),
              borderRadius: BorderRadius.circular(999),
            ),
          ),
        );
      },
    );
  }
}

class _OrbitPainter extends CustomPainter {
  const _OrbitPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height / 2);
    final Paint ring = Paint()
      ..color = Colors.white.withValues(alpha: 0.24)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    canvas.drawCircle(center, size.width / 2 - 4, ring);

    final Paint arc = Paint()
      ..color = Colors.white.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: size.width / 2 - 4),
      -1.2,
      1.1,
      false,
      arc,
    );

    final Paint dot = Paint()..color = Colors.white;
    canvas.drawCircle(Offset(size.width / 2, 6), 4.5, dot);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _CorporatePatternPainter extends CustomPainter {
  const _CorporatePatternPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final Paint line = Paint()
      ..color = Colors.white.withValues(alpha: 0.035)
      ..strokeWidth = 1;
    const double gap = 46;
    for (double x = 0; x <= size.width; x += gap) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), line);
    }
    for (double y = 0; y <= size.height; y += gap) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
    }
    final Paint glow = Paint()
      ..shader = RadialGradient(
        colors: <Color>[
          AppColors.primary.withValues(alpha: 0.18),
          Colors.transparent,
        ],
      ).createShader(
        Rect.fromCircle(center: Offset(size.width * 0.8, size.height * 0.2), radius: 220),
      );
    canvas.drawCircle(
      Offset(size.width * 0.8, size.height * 0.2),
      220,
      glow,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
