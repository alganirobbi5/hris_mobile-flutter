import 'dart:math';

import 'package:flutter/material.dart';

const Color _kKrem = Color(0xFFF6F2E9);
const Color _kHijau = Color(0xFFA8CE38);
const Color _kArang = Color(0xFF2E2E2E);
const Color _kAbu = Color(0xFFE9E6DF);

class LanyardCard extends StatefulWidget {
  const LanyardCard({
    super.key,
    required this.nama,
    required this.role,
    required this.companyName,
    required this.companyCode,
    required this.email,
    required this.username,
    required this.divisi,
    required this.departemen,
    required this.idKaryawan,
    required this.mobileNo,
    required this.statusAktif,
    required this.initials,
    this.avatarProvider,
  });

  final String nama;
  final String role;
  final String companyName;
  final String companyCode;
  final String email;
  final String username;
  final String divisi;
  final String departemen;
  final String idKaryawan;
  final String mobileNo;
  final bool statusAktif;
  final String initials;
  final ImageProvider? avatarProvider;

  @override
  State<LanyardCard> createState() => _LanyardCardState();
}

class _LanyardCardState extends State<LanyardCard>
    with TickerProviderStateMixin {
  late final AnimationController _idle;
  late final AnimationController _flip;

  bool _isFlipped = false;

  @override
  void initState() {
    super.initState();
    _idle = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 5200),
    )..repeat(reverse: true);
    _flip = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 780),
    );
  }

  @override
  void dispose() {
    _idle.dispose();
    _flip.dispose();
    super.dispose();
  }

  void _toggleFlip() {
    setState(() {
      _isFlipped = !_isFlipped;
    });
    if (_isFlipped) {
      _flip.forward();
    } else {
      _flip.reverse();
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _toggleFlip,
      child: AnimatedBuilder(
        animation: Listenable.merge(<Listenable>[_idle, _flip]),
        builder: (BuildContext context, Widget? child) {
          final double t = _idle.value;
          final double sway =
              sin(t * 2 * pi) * 0.030 + sin(t * 2 * pi * 0.43 + 1.1) * 0.016;
          final double bob =
              sin(t * 2 * pi * 0.61 + 0.3) * 3.0 +
              sin(t * 2 * pi * 0.29) * 1.8;

          final double flipValue = _flip.value;
          final double flipLift = sin(flipValue * pi) * 10;

          return Transform.translate(
            offset: Offset(0, bob - flipLift),
            child: Transform(
              alignment: Alignment.topCenter,
              transform: Matrix4.identity()
                ..setEntry(3, 2, 0.0016)
                ..rotateZ(sway * 0.5)
                ..rotateX(sway * 0.25),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  _buildStrap(),
                  Transform.translate(
                    offset: const Offset(0, -6),
                    child: _buildClip(),
                  ),
                  _buildFlippingCard(flipValue),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildFlippingCard(double flipValue) {
    final bool showBack = flipValue >= 0.5;
    final double angle = flipValue * pi;
    final double scale = 1 - sin(flipValue * pi) * 0.045;
    final Matrix4 transform = Matrix4.identity()
      ..setEntry(3, 2, 0.0022)
      ..rotateY(angle)
      ..scaleByDouble(scale, scale, 1.0, 1.0);

    return Transform(
      alignment: Alignment.center,
      transform: transform,
      child: Transform(
        alignment: Alignment.center,
        transform: Matrix4.identity()..rotateY(showBack ? pi : 0),
        child: showBack ? _buildBackCard() : _buildFrontCard(),
      ),
    );
  }

  Widget _buildStrap() {
    final double lebar = min(
      210.0,
      MediaQuery.sizeOf(context).width * 0.65,
    );
    return SizedBox(
      width: lebar,
      height: 58,
      child: CustomPaint(painter: const _StrapPainter()),
    );
  }

  Widget _buildClip() {
    return Container(
      width: 26,
      height: 18,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: <Color>[Color(0xFFE6E8F0), Colors.white, Color(0xFFC7CBD9)],
        ),
        borderRadius: BorderRadius.circular(5),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.18),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Center(
        child: Container(
          width: 10,
          height: 6,
          decoration: BoxDecoration(
            color: const Color(0xFF4436D6),
            borderRadius: BorderRadius.circular(3),
          ),
        ),
      ),
    );
  }

  BoxDecoration _cardDecoration() {
    return BoxDecoration(
      color: _kKrem,
      borderRadius: BorderRadius.circular(26),
      boxShadow: <BoxShadow>[
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.22),
          blurRadius: 30,
          offset: const Offset(0, 18),
        ),
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.10),
          blurRadius: 8,
          offset: const Offset(0, 4),
        ),
      ],
    );
  }

  BoxDecoration _backCardDecoration() {
    return BoxDecoration(
      borderRadius: BorderRadius.circular(26),
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[Color(0xFF353535), Color(0xFF232323)],
      ),
      boxShadow: <BoxShadow>[
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.22),
          blurRadius: 30,
          offset: const Offset(0, 18),
        ),
      ],
    );
  }

  Widget _buildFrontCard() {
    return _bingkaiKartu(AspectRatio(
      aspectRatio: 0.72,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double w = constraints.maxWidth;
          final double h = constraints.maxHeight;
          final String nama =
              widget.nama.trim().isEmpty ? 'Tanpa Nama' : widget.nama.trim();
          final String jabatan = widget.role.trim().isEmpty
              ? 'Employee'
              : widget.role.trim();
          return Container(
            decoration: _cardDecoration(),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(26),
              child: Stack(
                children: <Widget>[
                  const Positioned.fill(child: ColoredBox(color: _kKrem)),
                  Positioned(
                    top: -w * 0.22,
                    right: -w * 0.22,
                    child: Container(
                      width: w * 0.55,
                      height: w * 0.55,
                      decoration: const BoxDecoration(
                        color: _kHijau,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                  Positioned(
                    left: w * 0.13,
                    right: w * 0.13,
                    top: h * 0.17,
                    height: h * 0.48,
                    child: _fotoKartu(),
                  ),
                  const Positioned.fill(
                    child: CustomPaint(painter: _IdCardPainter()),
                  ),
                  Positioned(
                    left: w * 0.07,
                    right: w * 0.07,
                    top: h * 0.045,
                    child: _brandRow(),
                  ),
                  Positioned(
                    left: w * 0.08,
                    right: w * 0.34,
                    bottom: h * 0.14,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          nama,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: w * 0.082,
                            fontWeight: FontWeight.w800,
                            height: 1.05,
                            letterSpacing: -0.6,
                            color: _kArang,
                          ),
                        ),
                        SizedBox(height: h * 0.012),
                        Container(width: w * 0.16, height: 3, color: _kHijau),
                        SizedBox(height: h * 0.010),
                        Text(
                          jabatan,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: w * 0.032,
                            fontWeight: FontWeight.w600,
                            color: _kArang.withValues(alpha: 0.75),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Positioned(
                    right: w * 0.07,
                    bottom: h * 0.045,
                    child: Text(
                      widget.idKaryawan.trim().isEmpty
                          ? 'ID -'
                          : widget.idKaryawan.trim(),
                      style: TextStyle(
                        fontSize: w * 0.030,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    ));
  }

  Widget _bingkaiKartu(Widget child) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: child,
      ),
    );
  }

  Widget _brandRow() {
    final String nama = widget.companyName.trim().isEmpty
        ? 'HRIS Dignity'
        : widget.companyName.trim();
    return Row(
      children: <Widget>[
        Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            color: _kHijau,
            borderRadius: BorderRadius.circular(7),
          ),
          child: const Icon(
            Icons.business_rounded,
            size: 14,
            color: Colors.white,
          ),
        ),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            nama,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.2,
              color: _kArang,
            ),
          ),
        ),
      ],
    );
  }

  Widget _fotoKartu() {
    return Stack(
      alignment: Alignment.bottomCenter,
      children: <Widget>[
        Positioned.fill(
          child: Container(
            decoration: BoxDecoration(
              color: _kAbu,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(160),
                topRight: Radius.circular(160),
                bottomLeft: Radius.circular(18),
                bottomRight: Radius.circular(18),
              ),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.65),
                width: 2,
              ),
            ),
          ),
        ),
        Positioned(
          left: 10,
          right: 10,
          top: 22,
          bottom: 0,
          child: ClipRRect(
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(130),
              topRight: Radius.circular(130),
            ),
            child: _avatarContent(),
          ),
        ),
      ],
    );
  }
  Widget _avatarContent() {
    final Widget fallback = Center(
      child: Text(
        widget.initials.trim().isEmpty ? 'K' : widget.initials.trim(),
        style: const TextStyle(
          fontSize: 26,
          fontWeight: FontWeight.w800,
          color: _kArang,
        ),
      ),
    );
    final ImageProvider? provider = widget.avatarProvider;
    if (provider == null) return fallback;
    return Image(
      image: provider,
      fit: BoxFit.cover,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => fallback,
    );
  }

  Widget _buildBackCard() {
    return _bingkaiKartu(AspectRatio(
      aspectRatio: 0.72,
      child: Container(
      width: double.infinity,
      decoration: _backCardDecoration(),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Icon(
                    Icons.qr_code_rounded,
                    color: Colors.white.withValues(alpha: 0.9),
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'QR ABSEN',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 2.0,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.16),
                      blurRadius: 16,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: SizedBox(
                  width: 168,
                  height: 168,
                  child: CustomPaint(painter: const _QrPainter()),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                widget.nama,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${widget.companyCode} • ${widget.username}',
                style: TextStyle(
                  fontSize: 11.5,
                  color: Colors.white.withValues(alpha: 0.78),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 6,
                runSpacing: 6,
                children: <Widget>[
                  _chipInfo(Icons.mail_outline_rounded, widget.email),
                  _chipInfo(
                    Icons.person_outline_rounded,
                    widget.username.trim().isEmpty
                        ? ''
                        : '@${widget.username.trim()}',
                  ),
                  _chipInfo(Icons.work_outline_rounded, widget.role),
                  _chipInfo(Icons.apartment_rounded, widget.divisi),
                  _chipInfo(Icons.business_outlined, widget.departemen),
                  _chipInfo(
                    Icons.phone_outlined,
                    widget.mobileNo.trim().isEmpty
                        ? 'No. HP belum diisi'
                        : widget.mobileNo,
                  ),
                  _chipInfo(Icons.badge_outlined, widget.idKaryawan),
                  _chipInfo(
                    Icons.verified_user_outlined,
                    widget.statusAktif ? 'Aktif' : 'Nonaktif',
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'TAP UNTUK KEMBALI',
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.6,
                  color: Colors.white.withValues(alpha: 0.68),
                ),
              ),
            ],
          ),
        ),
      ),
      ),
    ));
  }

  Widget _chipInfo(IconData icon, String value) {
    final String text = value.trim();
    if (text.isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 11, color: Colors.white.withValues(alpha: 0.8)),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 9.5,
                color: Colors.white.withValues(alpha: 0.9),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _IdCardPainter extends CustomPainter {
  const _IdCardPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;

    final Path putih = Path()
      ..moveTo(0, h * 0.60)
      ..cubicTo(w * 0.22, h * 0.54, w * 0.42, h * 0.72, w * 0.66, h * 0.68)
      ..cubicTo(w * 0.82, h * 0.655, w * 0.92, h * 0.63, w, h * 0.61)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(putih, Paint()..color = Colors.white);

    final Path gelap = Path()
      ..moveTo(w * 0.56, h)
      ..cubicTo(w * 0.64, h * 0.88, w * 0.78, h * 0.85, w * 0.90, h * 0.79)
      ..cubicTo(w * 0.96, h * 0.76, w, h * 0.75, w, h * 0.75)
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(gelap, Paint()..color = _kArang);
  }

  @override
  bool shouldRepaint(covariant _IdCardPainter oldDelegate) => false;
}

class _StrapPainter extends CustomPainter {
  const _StrapPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = const Color(0xFF2E2E2E)
      ..strokeWidth = 11
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final Path path = Path()
      ..moveTo(size.width * 0.12, 0)
      ..lineTo(size.width * 0.38, size.height * 0.9)
      ..lineTo(size.width * 0.5, size.height)
      ..lineTo(size.width * 0.62, size.height * 0.9)
      ..lineTo(size.width * 0.88, 0);
    canvas.drawPath(path, paint);

    final Paint highlight = Paint()
      ..color = Colors.white.withValues(alpha: 0.18)
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;
    canvas.drawPath(path, highlight);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _QrPainter extends CustomPainter {
  const _QrPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final Paint dark = Paint()..color = const Color(0xFF1B1B2F);
    final Paint light = Paint()..color = const Color(0xFFFFFFFF);

    canvas.drawRect(Offset.zero & size, light);

    const List<int> widths = <int>[
      3, 1, 2, 1, 4, 2, 1, 3, 1, 2, 5, 1, 2, 3, 1, 4, 2, 1, 3, 1, 2, 4, 1,
      2, 3, 1, 5, 2, 1, 3,
    ];

    final double unit = size.width /
        (widths.fold<int>(0, (int sum, int w) => sum + w + 1) + 8);
    double x = unit * 4;
    final double top = unit * 5;
    final double bottom = size.height - unit * 5;

    for (int i = 0; i < widths.length; i++) {
      final double w = widths[i] * unit;
      final double h = (i % 4 == 0)
          ? bottom - top - unit * 2
          : bottom - top;
      canvas.drawRect(
        Rect.fromLTWH(x, top + (i % 4 == 0 ? unit : 0), w, h),
        dark,
      );
      x += w + unit;
    }

    final Paint frame = Paint()
      ..color = const Color(0xFF1B1B2F)
      ..style = PaintingStyle.stroke
      ..strokeWidth = unit * 2;
    canvas.drawRect(
      Rect.fromLTWH(unit, unit, size.width - unit * 2, size.height - unit * 2),
      frame,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
