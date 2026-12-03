import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';

import '../config/api_config.dart';
import '../config/avatar_catalog.dart';
import '../services/birthday_service.dart';

class BirthdaySurpriseDialog extends StatefulWidget {
  const BirthdaySurpriseDialog({
    super.key,
    required this.person,
  });

  final BirthdayPerson person;

  static Future<void> show(BuildContext context, BirthdayPerson person) {
    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Tutup ucapan ulang tahun',
      barrierColor: const Color(0x990F172A),
      transitionDuration: const Duration(milliseconds: 400),
      pageBuilder: (BuildContext context, Animation<double> animation,
              Animation<double> secondaryAnimation) =>
          BirthdaySurpriseDialog(person: person),
    );
  }

  @override
  State<BirthdaySurpriseDialog> createState() =>
      _BirthdaySurpriseDialogState();
}

class _BirthdaySurpriseDialogState extends State<BirthdaySurpriseDialog>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 5),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String get _initials {
    final List<String> parts =
        widget.person.nama.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    final String first = parts.first[0];
    final String last =
        parts.length > 1 && parts.last.isNotEmpty ? parts.last[0] : '';
    return (first + last).toUpperCase();
  }

  Widget _avatar() {
    final String? value = widget.person.avatarValue;
    Widget? image;
    if (value != null && value.isNotEmpty) {
      if (value.startsWith('data:')) {
        try {
          final String payload = value.substring(value.indexOf(',') + 1);
          image = Image.memory(
            base64Decode(payload),
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          );
        } catch (_) {
          image = null;
        }
      } else if (value.startsWith('http')) {
        image = Image.network(
          ApiConfig.secureWebUrl(value),
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => const SizedBox.shrink(),
        );
      } else if (value.startsWith('assets/')) {
        image = Image.asset(
          value,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => const SizedBox.shrink(),
        );
      }
    }
    image ??= ProfileAvatarCatalog.byId(widget.person.avatarId) == null
        ? null
        : Image.asset(
            ProfileAvatarCatalog.byId(widget.person.avatarId)!.assetPath,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          );

    return Container(
      width: 96,
      height: 96,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 4),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x66FDE047),
            blurRadius: 24,
            spreadRadius: 4,
          ),
        ],
      ),
      child: ClipOval(
        child: SizedBox.expand(
          child: image ??
              Container(
                color: Colors.white,
                alignment: Alignment.center,
                child: Text(
                  _initials,
                  style: const TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF6D28D9),
                  ),
                ),
              ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final int ke = widget.person.ulangTahunKe(DateTime.now());
    final String ucapan = widget.person.isSelf
        ? 'Selamat ulang tahun, @${widget.person.nama}!'
        : '@${widget.person.nama} telah ulang tahun. '
            'Yuk ucapkan dan doakan ke beliau!';

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0.6, end: 1),
        duration: const Duration(milliseconds: 550),
        curve: Curves.elasticOut,
        builder: (BuildContext context, double scale, Widget? child) =>
            Transform.scale(scale: scale, child: child),
        child: Stack(
          clipBehavior: Clip.none,
          children: <Widget>[
            AnimatedBuilder(
              animation: _controller,
              builder: (BuildContext context, Widget? child) {
                final double t = _controller.value * 2 * pi;
                return Positioned.fill(
                  child: Stack(
                    children: <Widget>[
                      Positioned(
                        left: 12 + sin(t) * 8,
                        top: 28 + cos(t) * 10,
                        child: const Text('🎉', style: TextStyle(fontSize: 24)),
                      ),
                      Positioned(
                        right: 14 + cos(t) * 8,
                        top: 76 + sin(t) * 12,
                        child: const Text('✨', style: TextStyle(fontSize: 22)),
                      ),
                      Positioned(
                        left: 22 + cos(t + 1) * 10,
                        bottom: 96 + sin(t) * 8,
                        child: const Text('🎂', style: TextStyle(fontSize: 24)),
                      ),
                      Positioned(
                        right: 24 + sin(t + 2) * 8,
                        bottom: 64 + cos(t) * 10,
                        child: const Text('🎈', style: TextStyle(fontSize: 22)),
                      ),
                    ],
                  ),
                );
              },
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(28),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: <Color>[
                    Color(0xFF7C3AED),
                    Color(0xFFDB2777),
                    Color(0xFFF97316),
                  ],
                ),
                boxShadow: const <BoxShadow>[
                  BoxShadow(
                    color: Color(0x66000000),
                    blurRadius: 30,
                    offset: Offset(0, 14),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const Text(
                    'SURPRISE!',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 2,
                      color: Color(0xFFFEF9C3),
                    ),
                  ),
                  const SizedBox(height: 18),
                  _avatar(),
                  const SizedBox(height: 16),
                  Text(
                    '@${widget.person.nama}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      'Ulang tahun ke-$ke',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    ucapan,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      height: 1.4,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Semoga panjang umur, sehat selalu, rezeki melimpah, '
                    'dan setiap harinya dipenuhi kebahagiaan. Aamiin.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.5,
                      color: Color(0xFFFFF7ED),
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: const Color(0xFF7C3AED),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text(
                        'Tutup',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
