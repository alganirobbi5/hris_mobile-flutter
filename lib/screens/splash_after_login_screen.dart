import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import '../services/app_session.dart';
import '../services/company_profile.dart';
import '../services/login_profile_service.dart';
import '../theme/app_theme.dart';
import '../utils/avatar_image.dart';
import '../widgets/company_logo_view.dart';
import '../widgets/login_hero.dart';
import 'main_screen.dart';

/// Loading setelah login: kartu karyawan dengan foto profil pengguna dipindai,
/// lalu dicentang ketika datanya siap.
class SplashAfterLoginScreen extends StatefulWidget {
  const SplashAfterLoginScreen({super.key, this.httpClient, this.tujuan});

  final http.Client? httpClient;

  /// Halaman setelah loading; bawaan [MainScreen].
  final WidgetBuilder? tujuan;

  @override
  State<SplashAfterLoginScreen> createState() => _SplashAfterLoginScreenState();
}

class _SplashAfterLoginScreenState extends State<SplashAfterLoginScreen>
    with TickerProviderStateMixin {
  static const List<String> _statuses = <String>[
    'Memeriksa kartu karyawan',
    'Memuat data perusahaan',
    'Menyesuaikan hak akses',
  ];

  /// Pemindaian paling cepat 2,4 detik dan paling lama 3,9 detik, lalu centang
  /// tampil 0,6 detik. Total tetap 3 sampai 4,5 detik.
  static const Duration _minimal = Duration(milliseconds: 2400);
  static const Duration _maksimal = Duration(milliseconds: 3900);
  static const Duration _tampilCentang = Duration(milliseconds: 600);

  late final http.Client _client = widget.httpClient ?? http.Client();
  late final AnimationController _masuk = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..forward();
  late final AnimationController _ayun = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3600),
  );
  late final AnimationController _pindai = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  Timer? _timerMinimal;
  Timer? _timerMaksimal;
  Timer? _timerPindah;
  Timer? _timerStatus;
  bool _waktuCukup = false;
  bool _dataSiap = false;
  bool _selesai = false;
  int _status = 0;
  String _jabatan = '';
  ImageProvider? _foto;

  @override
  void initState() {
    super.initState();
    _timerMinimal = Timer(_minimal, () {
      _waktuCukup = true;
      _cobaSelesai();
    });
    _timerMaksimal = Timer(_maksimal, _tandaiSelesai);
    _timerStatus = Timer.periodic(const Duration(milliseconds: 1000), (_) {
      if (_status < _statuses.length - 1) setState(() => _status++);
    });
    _siapkanData();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!MediaQuery.disableAnimationsOf(context) && !_ayun.isAnimating) {
      _ayun.repeat();
      _pindai.repeat(reverse: true);
    }
  }

  Future<void> _siapkanData() async {
    await Future.wait(<Future<void>>[_siapkanProfil(), _siapkanPerusahaan()]);
    _dataSiap = true;
    _cobaSelesai();
  }

  Future<void> _siapkanPerusahaan() async {
    try {
      await CompanyProfile.fetch(client: _client);
      if (mounted) setState(() {});
    } catch (_) {
      // Logo tersimpan tetap dipakai bila server lambat.
    }
  }

  Future<void> _siapkanProfil() async {
    final String? tersimpan = await LoginProfile.fotoTersimpan();
    await _pasangFoto(tersimpan);
    if (!mounted) return;
    final LoginProfile? profil = await LoginProfile.muat(_client);
    if (!mounted || profil == null) return;
    setState(() => _jabatan = profil.jabatan);
    if (profil.foto != tersimpan) await _pasangFoto(profil.foto);
  }

  /// Foto baru ditampilkan setelah selesai dimuat, agar tidak berkedip.
  Future<void> _pasangFoto(String? sumber) async {
    final ImageProvider? foto = avatarImageProvider(sumber);
    if (foto == null || !mounted) return;
    bool gagal = false;
    await precacheImage(foto, context, onError: (_, _) => gagal = true);
    if (mounted && !gagal) setState(() => _foto = foto);
  }

  void _cobaSelesai() {
    if (_waktuCukup && _dataSiap) _tandaiSelesai();
  }

  void _tandaiSelesai() {
    if (!mounted || _selesai) return;
    _timerMinimal?.cancel();
    _timerMaksimal?.cancel();
    _timerStatus?.cancel();
    _pindai.stop();
    setState(() => _selesai = true);
    _timerPindah = Timer(_tampilCentang, () {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: widget.tujuan ?? (_) => const MainScreen(),
        ),
      );
    });
  }

  @override
  void dispose() {
    _timerMinimal?.cancel();
    _timerMaksimal?.cancel();
    _timerPindah?.cancel();
    _timerStatus?.cancel();
    _masuk.dispose();
    _ayun.dispose();
    _pindai.dispose();
    if (widget.httpClient == null) _client.close();
    super.dispose();
  }

  String get _nama {
    final String nama =
        (AppSession.name ?? AppSession.username ?? '').trim();
    return nama.isEmpty ? 'Karyawan' : nama;
  }

  String get _namaPerusahaan {
    final String nama = (AppSession.getCompanyName() ?? '').trim().isNotEmpty
        ? AppSession.getCompanyName()!.trim()
        : CompanyProfile.current.name.trim();
    return nama.isEmpty ? 'HRIS Dignity' : nama;
  }

  String get _teksJabatan {
    if (_jabatan.isNotEmpty) return _jabatan;
    final String role = (AppSession.role ?? '').toLowerCase();
    return switch (role) {
      'hr' => 'HRD',
      'super_admin' || 'superadmin' => 'Super Admin',
      _ => AppSession.isLeaveLeader ? 'Head/Atasan Divisi' : 'Karyawan',
    };
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppColors.primary,
        body: SizedBox.expand(
          child: CustomPaint(
            painter: const LoginBackgroundPainter(),
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints c) {
                final double lebar = math.min(
                  math.min(c.maxWidth * 0.66, 280),
                  c.maxHeight * 0.34,
                );
                final double tali = c.maxHeight * 0.17;
                return Column(
                  children: <Widget>[
                    AnimatedBuilder(
                      animation: Listenable.merge(<Listenable>[_masuk, _ayun]),
                      builder: (BuildContext context, Widget? child) {
                        final double turun =
                            Curves.easeOutBack.transform(_masuk.value);
                        return Transform.translate(
                          offset: Offset(0, (turun - 1) * c.maxHeight * 0.6),
                          child: Transform.rotate(
                            alignment: Alignment.topCenter,
                            angle:
                                math.sin(_ayun.value * 2 * math.pi) * 0.045,
                            child: child,
                          ),
                        );
                      },
                      child: _kartuBertali(lebar, tali),
                    ),
                    Expanded(
                      child: SafeArea(
                        top: false,
                        child: FadeTransition(
                          opacity: _masuk,
                          child: _keterangan(),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _kartuBertali(double lebar, double tali) {
    return SizedBox(
      width: lebar,
      height: tali + lebar * 1.42,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          Positioned(
            top: tali,
            left: 0,
            right: 0,
            bottom: 0,
            child: _kartu(lebar),
          ),
          // Tali memanjang melewati tepi atas agar tidak putus saat berayun.
          Positioned(
            top: -120,
            left: 0,
            right: 0,
            height: tali + 120 + lebar * 0.09,
            child: const CustomPaint(painter: _TaliPainter()),
          ),
        ],
      ),
    );
  }

  Widget _kartu(double w) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(w * 0.11),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x8C1A1466),
            blurRadius: 50,
            spreadRadius: -14,
            offset: Offset(0, 30),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(w * 0.11),
        child: Stack(
          children: <Widget>[
            const Positioned.fill(child: CustomPaint(painter: _HoloPainter())),
            Align(
              alignment: Alignment.topCenter,
              child: Container(
                margin: EdgeInsets.only(top: w * 0.045),
                width: w * 0.24,
                height: w * 0.05,
                decoration: BoxDecoration(
                  color: const Color(0xFFD5D3EC),
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(w * 0.07, w * 0.15, w * 0.07, 0),
              child: Column(
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      SizedBox(
                        width: w * 0.13,
                        height: w * 0.13,
                        child: const FittedBox(
                          child: SizedBox(
                            width: 44,
                            height: 44,
                            child: CompanyLogoView(),
                          ),
                        ),
                      ),
                      SizedBox(width: w * 0.035),
                      Expanded(
                        child: Text(
                          _namaPerusahaan,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: w * 0.052,
                            height: 1.2,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: w * 0.07),
                  _fotoProfil(w * 0.48),
                  SizedBox(height: w * 0.06),
                  Text(
                    AppSession.namaDepanBelakang(_nama) ?? _nama,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: w * 0.085,
                      height: 1.2,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  SizedBox(height: w * 0.02),
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: w * 0.05,
                      vertical: w * 0.018,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      _teksJabatan,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: w * 0.052,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primaryDark,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (!_selesai)
              Positioned.fill(
                child: AnimatedBuilder(
                  animation: _pindai,
                  builder: (BuildContext context, _) => Align(
                    alignment: Alignment(
                      0,
                      Curves.easeInOut.transform(_pindai.value) * 1.7 - 0.85,
                    ),
                    child: const _GarisPindai(),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _fotoProfil(double sisi) {
    final List<String> kata = _nama.split(RegExp(r'\s+'));
    final String inisial = kata.length == 1
        ? kata.first.characters.first
        : '${kata.first.characters.first}${kata.last.characters.first}';
    final ImageProvider? foto = _foto;
    return SizedBox(
      width: sisi,
      height: sisi,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          Container(
            padding: EdgeInsets.all(sisi * 0.035),
            decoration: const BoxDecoration(
              gradient: AppColors.primaryGradient,
              shape: BoxShape.circle,
            ),
            child: Container(
              padding: EdgeInsets.all(sisi * 0.03),
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
              child: ClipOval(
                child: ColoredBox(
                  color: const Color(0xFFEDEBFF),
                  child: SizedBox.expand(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 300),
                      child: foto == null
                          ? Center(
                              key: const ValueKey<String>('inisial'),
                              child: Text(
                                inisial.toUpperCase(),
                                style: TextStyle(
                                  fontSize: sisi * 0.32,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.primary,
                                ),
                              ),
                            )
                          : SizedBox.expand(
                              key: ObjectKey(foto),
                              child: Image(
                                image: foto,
                                fit: BoxFit.cover,
                                gaplessPlayback: true,
                                semanticLabel: 'Foto profil',
                              ),
                            ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            right: -sisi * 0.02,
            bottom: sisi * 0.01,
            child: AnimatedScale(
              scale: _selesai ? 1 : 0,
              duration: const Duration(milliseconds: 350),
              curve: Curves.easeOutBack,
              child: Container(
                width: sisi * 0.32,
                height: sisi * 0.32,
                decoration: BoxDecoration(
                  color: AppColors.success,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 3),
                ),
                child: Icon(
                  Icons.check_rounded,
                  size: sisi * 0.2,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _keterangan() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(28, 20, 28, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              'Selamat datang, ${_nama.split(RegExp(r'\s+')).first}!',
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 24,
                height: 1.2,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.6,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 8),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 280),
              child: Text(
                _selesai ? 'Kartu disetujui, silakan masuk' : _statuses[_status],
                key: ValueKey<int>(_selesai ? -1 : _status),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14, color: Color(0xFFE9E7FF)),
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: 170,
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0, end: _selesai ? 1 : 0.88),
                duration: _selesai
                    ? const Duration(milliseconds: 300)
                    : _maksimal,
                curve: Curves.easeOutCubic,
                builder: (BuildContext context, double nilai, _) =>
                    LinearProgressIndicator(
                  value: nilai,
                  minHeight: 5,
                  borderRadius: BorderRadius.circular(99),
                  color: Colors.white,
                  backgroundColor: Colors.white.withValues(alpha: 0.24),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GarisPindai extends StatelessWidget {
  const _GarisPindai();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 3,
      decoration: const BoxDecoration(
        color: Color(0xFFFFB02E),
        boxShadow: <BoxShadow>[
          BoxShadow(color: Color(0x99FFB02E), blurRadius: 16, spreadRadius: 3),
        ],
      ),
    );
  }
}

class _HoloPainter extends CustomPainter {
  const _HoloPainter();

  @override
  void paint(Canvas canvas, Size size) {
    for (final (Offset p, Color warna) in <(Offset, Color)>[
      (const Offset(1, 0), const Color(0x73B9AEFF)),
      (const Offset(1, 0.42), const Color(0x59FFE0A8)),
      (const Offset(0.5, 0), const Color(0x4DFFB9DD)),
      (const Offset(0, 1), const Color(0x599FE0FF)),
    ]) {
      final Rect r = Rect.fromCircle(
        center: Offset(size.width * p.dx, size.height * p.dy),
        radius: size.width * 0.55,
      );
      canvas.drawRect(
        r,
        Paint()
          ..shader = RadialGradient(
            colors: <Color>[warna, warna.withValues(alpha: 0)],
          ).createShader(r),
      );
    }
  }

  @override
  bool shouldRepaint(_HoloPainter oldDelegate) => false;
}

/// Tali lanyard berbentuk V dengan klip logam.
class _TaliPainter extends CustomPainter {
  const _TaliPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double tengah = w / 2;
    final double klip = size.height - w * 0.19;
    final double tebal = w * 0.075;
    void pita(double arah, List<Color> warna) {
      final Path p = Path()
        ..moveTo(tengah + arah * w * 0.36, 0)
        ..lineTo(tengah + arah * w * 0.36 + tebal * 1.3, 0)
        ..lineTo(tengah + tebal * 0.6, klip)
        ..lineTo(tengah - tebal * 0.6, klip)
        ..close();
      canvas.drawPath(
        p,
        Paint()
          ..shader = LinearGradient(colors: warna).createShader(p.getBounds()),
      );
    }

    pita(-1.2, const <Color>[Color(0xFFD98A00), Color(0xFFF0A020)]);
    pita(0.84, const <Color>[Color(0xFFFFC55C), Color(0xFFFFB02E)]);

    final Rect logam = Rect.fromCenter(
      center: Offset(tengah, klip + w * 0.03),
      width: w * 0.15,
      height: w * 0.085,
    );
    final Paint kilau = Paint()
      ..shader = const LinearGradient(
        colors: <Color>[Color(0xFF9AA3B8), Colors.white, Color(0xFF8790A8)],
      ).createShader(logam);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(
          tengah - w * 0.04,
          logam.bottom - 2,
          tengah + w * 0.04,
          size.height,
        ),
        Radius.circular(w * 0.04),
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.02
        ..color = const Color(0xFFAAB2C5),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(logam, Radius.circular(w * 0.025)),
      kilau,
    );
  }

  @override
  bool shouldRepaint(_TaliPainter oldDelegate) => false;
}
