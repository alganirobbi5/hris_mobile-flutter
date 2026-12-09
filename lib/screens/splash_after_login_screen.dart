import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../config/api_config.dart';
import '../services/app_session.dart';
import '../services/company_profile.dart';
import '../theme/app_theme.dart';
import 'main_screen.dart';

class SplashAfterLoginScreen extends StatefulWidget {
  const SplashAfterLoginScreen({super.key});

  @override
  State<SplashAfterLoginScreen> createState() => _SplashAfterLoginScreenState();
}

class _SplashAfterLoginScreenState extends State<SplashAfterLoginScreen>
    with TickerProviderStateMixin {
  static const List<String> _statuses = <String>[
    'Menyiapkan workspace',
    'Memuat data perusahaan',
    'Menyesuaikan hak akses',
  ];

  late final AnimationController _entrance;
  late final AnimationController _loop;
  Timer? _navigateTimer;

  String get _companyName {
    final String name = AppSession.getCompanyName()?.trim() ??
        CompanyProfile.current.name.trim();
    return name.isEmpty ? 'HRIS Dignity' : name;
  }

  String get _initial {
    final String name = _companyName.trim();
    if (name.isEmpty) return 'H';
    return String.fromCharCode(name.runes.first).toUpperCase();
  }

  String _logo = '';

  void _muatLogoDariPenyimpanan() {
    CompanyProfile.load().then((CompanyProfileData data) {
      if (!mounted) return;
      setState(() => _logo = data.logo);
    });
  }

  /// Logo perusahaan untuk layar loading; bukan logo aplikasi.
  Widget _logoPerusahaan() {
    final String logo = _logo.trim();
    if (logo.startsWith('data:image/')) {
      final int comma = logo.indexOf(',');
      if (comma > 0) {
        try {
          return Padding(
            padding: const EdgeInsets.all(8),
            child: Image.memory(
              base64Decode(logo.substring(comma + 1)),
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => _logoFallback(),
            ),
          );
        } catch (_) {
          // lanjut ke fallback
        }
      }
    }
    if (logo.isNotEmpty) {
      final String url = ApiConfig.resolveFileUrl(logo);
      if (url.isNotEmpty) {
        return Padding(
          padding: const EdgeInsets.all(8),
          child: Image.network(
            url,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => _logoFallback(),
          ),
        );
      }
    }
    return _logoFallback();
  }

  Widget _logoFallback() {
    return Center(
      child: Text(
        _initial,
        style: const TextStyle(
          fontSize: 46,
          fontWeight: FontWeight.w900,
          color: AppColors.primary,
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _entrance = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..forward();
    _loop = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat();

    _navigateTimer = Timer(const Duration(milliseconds: 3000), () {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(builder: (_) => const MainScreen()),
      );
    });

    _muatLogoDariPenyimpanan();
    CompanyProfile.revision.addListener(_muatLogoDariPenyimpanan);
    unawaited(CompanyProfile.fetch().catchError((Object _) => null));
  }

  @override
  void dispose() {
    CompanyProfile.revision.removeListener(_muatLogoDariPenyimpanan);
    _navigateTimer?.cancel();
    _entrance.dispose();
    _loop.dispose();
    super.dispose();
  }

  double _stage(double start, double end) {
    final double value =
        ((_entrance.value - start) / (end - start)).clamp(0.0, 1.0);
    return Curves.easeOutCubic.transform(value);
  }

  @override
  Widget build(BuildContext context) {
    final double ghostSize =
        (MediaQuery.sizeOf(context).shortestSide * 0.9).clamp(220.0, 380.0);

    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FC),
      body: AnimatedBuilder(
        animation: Listenable.merge(<Listenable>[_entrance, _loop]),
        builder: (BuildContext context, Widget? child) {
          final double logoIn = _stage(0, 0.55);
          final double textIn = _stage(0.2, 0.75);
          final double footIn = _stage(0.45, 1);
          final double pulse =
              (math.sin(_loop.value * math.pi * 2) + 1) / 2;

          return Stack(
            children: <Widget>[
              Positioned.fill(
                child: CustomPaint(painter: _AuroraPainter(_loop)),
              ),
              Positioned.fill(
                child: IgnorePointer(
                  child: Center(
                    child: Text(
                      _initial,
                      style: TextStyle(
                        fontSize: ghostSize,
                        fontWeight: FontWeight.w900,
                        height: 1,
                        color: AppColors.textPrimary.withValues(alpha: 0.035),
                      ),
                    ),
                  ),
                ),
              ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(28, 24, 28, 22),
                  child: Column(
                    children: <Widget>[
                      const Spacer(flex: 5),
                      _LogoMark(
                        progress: logoIn,
                        pulse: pulse,
                        logo: _logoPerusahaan(),
                      ),
                      const SizedBox(height: 30),
                      Opacity(
                        opacity: textIn,
                        child: Transform.translate(
                          offset: Offset(0, (1 - textIn) * 14),
                          child: Column(
                            children: <Widget>[
                              Text(
                                _companyName,
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 26,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.6,
                                  height: 1.18,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                'HRIS DIGNITY',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 3.4,
                                  color: AppColors.textSecondary
                                      .withValues(alpha: 0.9),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const Spacer(flex: 4),
                      Opacity(
                        opacity: footIn,
                        child: _LoadingStatus(
                          progress: _loop.value,
                          statuses: _statuses,
                        ),
                      ),
                      const Spacer(flex: 2),
                      Opacity(
                        opacity: footIn * 0.9,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            Icon(
                              Icons.lock_outline_rounded,
                              size: 12,
                              color: AppColors.textSecondary
                                  .withValues(alpha: 0.65),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              'Koneksi aman',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textSecondary
                                    .withValues(alpha: 0.65),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Container(
                              width: 3,
                              height: 3,
                              decoration: BoxDecoration(
                                color: AppColors.textSecondary
                                    .withValues(alpha: 0.35),
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              'HRIS Dignity',
                              style: TextStyle(
                                fontSize: 10.5,
                                color: AppColors.textSecondary
                                    .withValues(alpha: 0.55),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _LogoMark extends StatelessWidget {
  const _LogoMark({
    required this.progress,
    required this.pulse,
    required this.logo,
  });

  final double progress;
  final double pulse;
  final Widget logo;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: progress,
      child: Transform.translate(
        offset: Offset(0, (1 - progress) * 24),
        child: Transform.scale(
          scale: 0.92 + progress * 0.08,
          child: SizedBox(
            width: 168,
            height: 168,
            child: Stack(
              alignment: Alignment.center,
              children: <Widget>[
                Container(
                  width: 126 + pulse * 38,
                  height: 126 + pulse * 38,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppColors.primary
                          .withValues(alpha: 0.16 * (1 - pulse)),
                    ),
                  ),
                ),
                Container(
                  width: 144,
                  height: 144,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0x0F1B1B2F)),
                  ),
                ),
                Container(
                  width: 104,
                  height: 104,
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(32),
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: AppColors.primary.withValues(alpha: 0.20),
                        blurRadius: 40,
                        spreadRadius: -6,
                        offset: const Offset(0, 18),
                      ),
                      const BoxShadow(
                        color: Color(0x141B1B2F),
                        blurRadius: 12,
                        spreadRadius: -4,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(27),
                    child: Semantics(
                      label: 'Logo perusahaan',
                      child: logo,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LoadingStatus extends StatelessWidget {
  const _LoadingStatus({required this.progress, required this.statuses});

  final double progress;
  final List<String> statuses;

  @override
  Widget build(BuildContext context) {
    final int index = (progress * statuses.length).floor() % statuses.length;
    final double sweep = Curves.easeInOut.transform(progress);

    return Column(
      children: <Widget>[
        SizedBox(
          width: 168,
          height: 3,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: Stack(
              children: <Widget>[
                const Positioned.fill(
                  child: ColoredBox(color: Color(0x0F1B1B2F)),
                ),
                Positioned(
                  left: sweep * 232 - 64,
                  top: 0,
                  bottom: 0,
                  width: 64,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: <Color>[
                          AppColors.primary.withValues(alpha: 0),
                          AppColors.primary,
                          AppColors.blue,
                          AppColors.blue.withValues(alpha: 0),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 280),
          child: Text(
            statuses[index],
            key: ValueKey<int>(index),
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Memuat data perusahaan dan hak akses',
          style: TextStyle(
            fontSize: 11,
            color: AppColors.textSecondary.withValues(alpha: 0.8),
          ),
        ),
      ],
    );
  }
}

class _AuroraPainter extends CustomPainter {
  _AuroraPainter(this.progress) : super(repaint: progress);

  final Animation<double> progress;

  @override
  void paint(Canvas canvas, Size size) {
    final double t = progress.value * math.pi * 2;
    final double shortest = size.shortestSide;
    _drawGlow(
      canvas,
      center: Offset(
        size.width * (0.16 + 0.06 * math.sin(t)),
        size.height * (0.14 + 0.05 * math.cos(t)),
      ),
      radius: shortest * 0.75,
      color: AppColors.primary.withValues(alpha: 0.10),
    );
    _drawGlow(
      canvas,
      center: Offset(
        size.width * (0.88 + 0.05 * math.cos(t)),
        size.height * (0.84 + 0.05 * math.sin(t)),
      ),
      radius: shortest * 0.85,
      color: AppColors.blue.withValues(alpha: 0.08),
    );
  }

  void _drawGlow(
    Canvas canvas, {
    required Offset center,
    required double radius,
    required Color color,
  }) {
    final Paint paint = Paint()
      ..shader = RadialGradient(
        colors: <Color>[color, color.withValues(alpha: 0)],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, paint);
  }

  @override
  bool shouldRepaint(covariant _AuroraPainter oldDelegate) => false;
}
