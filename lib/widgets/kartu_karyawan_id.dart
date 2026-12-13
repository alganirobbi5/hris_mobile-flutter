import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/karyawan_service.dart';
import '../theme/app_theme.dart';

/// Kartu identitas karyawan datar (gaya KTP/ID card), bukan lanyard.
///
/// Ketuk kartu untuk membalik: sisi belakang memuat seluruh data karyawan dan
/// tombol chat WhatsApp.
class KartuKaryawanId extends StatefulWidget {
  const KartuKaryawanId({
    super.key,
    required this.item,
    this.avatarProvider,
    this.onChat,
  });

  final KaryawanItem item;
  final ImageProvider? avatarProvider;
  final VoidCallback? onChat;

  @override
  State<KartuKaryawanId> createState() => _KartuKaryawanIdState();
}

class _KartuKaryawanIdState extends State<KartuKaryawanId>
    with SingleTickerProviderStateMixin {
  late final AnimationController _flip = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 620),
  );

  bool _belakang = false;

  @override
  void dispose() {
    _flip.dispose();
    super.dispose();
  }

  void _toggle() {
    setState(() => _belakang = !_belakang);
    if (_belakang) {
      _flip.forward();
    } else {
      _flip.reverse();
    }
  }

  KaryawanItem get _item => widget.item;

  String get _nama => _item.namaLengkap.trim().isEmpty
      ? 'Tanpa Nama'
      : _item.namaLengkap.trim();

  List<MapEntry<String, String>> get _rincian => <MapEntry<String, String>>[
    MapEntry<String, String>('Nama', _nama),
    MapEntry<String, String>(
      'Username',
      _item.username.trim().isEmpty ? '' : '@${_item.username.trim()}',
    ),
    MapEntry<String, String>('Email', _item.email),
    MapEntry<String, String>('No. HP', _item.mobileNo),
    MapEntry<String, String>('Jabatan', _item.displayJabatan),
    MapEntry<String, String>('Posisi', _item.posisi),
    MapEntry<String, String>('Divisi', _item.divisi),
    MapEntry<String, String>('Departemen', _item.departemen),
    MapEntry<String, String>('NIK', _item.nik),
    MapEntry<String, String>('Tgl Lahir', _item.birthDate),
    MapEntry<String, String>('Jenis Kelamin', _item.jenisKelamin),
    MapEntry<String, String>('Tgl Bergabung', _item.tanggalBergabung),
    MapEntry<String, String>('Kontak Darurat', _item.emergencyContactName),
    MapEntry<String, String>('HP Darurat', _item.emergencyContactPhone),
  ].where((MapEntry<String, String> e) => e.value.trim().isNotEmpty).toList();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: AspectRatio(
          aspectRatio: 1.58,
          child: GestureDetector(
            onTap: _toggle,
            child: AnimatedBuilder(
              animation: _flip,
              builder: (BuildContext context, Widget? child) {
                final double value = _flip.value;
                final bool tampilBelakang = value >= 0.5;
                final double scale = 1 - math.sin(value * math.pi) * 0.04;
                return Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, 0.0015)
                    ..rotateY(value * math.pi)
                    ..scaleByDouble(scale, scale, 1.0, 1.0),
                  child: Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.identity()
                      ..rotateY(tampilBelakang ? math.pi : 0),
                    child: tampilBelakang ? _buildBack() : _buildFront(),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFront() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppColors.textPrimary.withValues(alpha: 0.05),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: <Widget>[
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            child: Container(
              width: 5,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[AppColors.primary, AppColors.blue],
                ),
              ),
            ),
          ),
          Positioned(
            top: -46,
            right: -38,
            child: Container(
              width: 140,
              height: 140,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.primary.withValues(alpha: 0.06),
              ),
            ),
          ),
          Positioned(
            bottom: -56,
            right: 40,
            child: Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.blue.withValues(alpha: 0.05),
              ),
            ),
          ),
          Positioned(
            top: 26,
            right: 10,
            child: Icon(
              Icons.badge_outlined,
              size: 62,
              color: AppColors.primary.withValues(alpha: 0.05),
            ),
          ),
          const Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(painter: _PolaTitikPainter()),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Container(
                        width: 66,
                        height: 82,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: AppColors.border,
                            width: 1.4,
                          ),
                          color: AppColors.field,
                        ),
                        clipBehavior: Clip.antiAlias,
                        alignment: Alignment.center,
                        child: _avatar(),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              _nama,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                                height: 1.15,
                                letterSpacing: -0.2,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _item.displayJabatan,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            if (_item.username.trim().isNotEmpty)
                              _barisInfo(
                                Icons.alternate_email_rounded,
                                '@${_item.username.trim()}',
                              ),
                            if (_item.email.trim().isNotEmpty)
                              _barisInfo(
                                Icons.mail_outline_rounded,
                                _item.email.trim(),
                              ),
                            if (_item.nik.trim().isNotEmpty)
                              _barisInfo(
                                Icons.assignment_ind_outlined,
                                'NIK ${_item.nik.trim()}',
                              ),
                            if (_item.mobileNo.trim().isNotEmpty)
                              _barisInfo(
                                Icons.phone_outlined,
                                _item.mobileNo.trim(),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: AppColors.border)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: <Widget>[
                    Icon(
                      Icons.flip_rounded,
                      size: 13,
                      color: AppColors.textSecondary.withValues(alpha: 0.8),
                    ),
                    const SizedBox(width: 4),
                    const Text(
                      'KETUK UNTUK DETAIL',
                      style: TextStyle(
                        fontSize: 7.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBack() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppColors.textPrimary.withValues(alpha: 0.08),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: <Widget>[
          Container(
            height: 30,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            color: AppColors.primary,
            alignment: Alignment.centerLeft,
            child: const Text(
              'DATA KARYAWAN',
              style: TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.2,
                color: Colors.white,
              ),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Expanded(
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      child: LayoutBuilder(
                        builder:
                            (BuildContext context, BoxConstraints constraints) {
                              final double lebar =
                                  (constraints.maxWidth - 10) / 2;
                              return Wrap(
                                spacing: 10,
                                runSpacing: 6,
                                children: <Widget>[
                                  for (final MapEntry<String, String> entry
                                      in _rincian)
                                    SizedBox(
                                      width: lebar,
                                      child: _rincianItem(
                                        entry.key,
                                        entry.value,
                                      ),
                                    ),
                                ],
                              );
                            },
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _item.mobileNo.trim().isEmpty
                          ? null
                          : widget.onChat,
                      icon: const Icon(
                        Icons.chat_bubble_outline_rounded,
                        size: 16,
                      ),
                      label: const Text('Chat WhatsApp'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(36),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _barisInfo(IconData icon, String value) {
    return Padding(
      padding: const EdgeInsets.only(top: 3),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 11, color: AppColors.textSecondary),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _rincianItem(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label.toUpperCase(),
          style: const TextStyle(
            fontSize: 7.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.5,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 1),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    );
  }

  Widget _avatar() {
    final Widget fallback = Center(
      child: Text(
        _inisial(),
        style: const TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w800,
          color: AppColors.primary,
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

  String _inisial() {
    final List<String> bagian = _nama
        .split(RegExp(r'\s+'))
        .where((String value) => value.isNotEmpty)
        .toList();
    if (bagian.isEmpty) return 'K';
    if (bagian.length == 1) return bagian.first.substring(0, 1).toUpperCase();
    return '${bagian.first.substring(0, 1)}${bagian.last.substring(0, 1)}'
        .toUpperCase();
  }
}

class _PolaTitikPainter extends CustomPainter {
  const _PolaTitikPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = AppColors.primary.withValues(alpha: 0.07);
    const double jarak = 14;
    for (double x = size.width - 96; x < size.width; x += jarak) {
      for (double y = 12; y < 96; y += jarak) {
        canvas.drawCircle(Offset(x, y), 1.25, paint);
      }
    }
    for (double x = 14; x < 74; x += jarak) {
      for (double y = size.height - 64; y < size.height - 6; y += jarak) {
        canvas.drawCircle(Offset(x, y), 1.25, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PolaTitikPainter oldDelegate) => false;
}
