import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/karyawan_service.dart';
import '../theme/app_theme.dart';

/// Kartu karyawan bergaya kartu debit (landscape) dengan foto.
///
/// Ketuk kartu untuk membalik: sisi belakang memuat seluruh data karyawan dan
/// tombol chat WhatsApp.
class KartuKaryawanDebit extends StatefulWidget {
  const KartuKaryawanDebit({
    super.key,
    required this.item,
    required this.companyName,
    required this.companyCode,
    this.avatarProvider,
    this.onChat,
  });

  final KaryawanItem item;
  final String companyName;
  final String companyCode;
  final ImageProvider? avatarProvider;
  final VoidCallback? onChat;

  @override
  State<KartuKaryawanDebit> createState() => _KartuKaryawanDebitState();
}

class _KartuKaryawanDebitState extends State<KartuKaryawanDebit>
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

  String get _nama =>
      _item.namaLengkap.trim().isEmpty ? 'Tanpa Nama' : _item.namaLengkap.trim();

  String get _idKartu =>
      _item.id > 0 ? _item.id.toString().padLeft(4, '0') : '0000';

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
        MapEntry<String, String>(
          'Status',
          _item.statusAktif ? 'Aktif' : 'Nonaktif',
        ),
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
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            Color(0xFF4C3BD6),
            AppColors.primary,
            Color(0xFF3B82F6),
          ],
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.35),
            blurRadius: 22,
            offset: const Offset(0, 12),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: <Widget>[
          Positioned(
            right: -40,
            top: -50,
            child: Container(
              width: 160,
              height: 160,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.08),
              ),
            ),
          ),
          Positioned(
            left: -30,
            bottom: -50,
            child: Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.06),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.credit_card_rounded,
                        size: 16,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        widget.companyName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.2,
                          color: Colors.white.withValues(alpha: 0.9),
                        ),
                      ),
                    ),
                    Text(
                      widget.companyCode,
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.white.withValues(alpha: 0.7),
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                Row(
                  children: <Widget>[
                    Container(
                      width: 64,
                      height: 76,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.7),
                          width: 1.5,
                        ),
                        color: Colors.white.withValues(alpha: 0.12),
                      ),
                      clipBehavior: Clip.antiAlias,
                      alignment: Alignment.center,
                      child: _avatar(),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            _nama,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                              height: 1.15,
                              letterSpacing: -0.3,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              _item.displayJabatan,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.4,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                Row(
                  children: <Widget>[
                    _chipEmas(),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '••••  ••••  ••••  $_idKartu',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.4,
                          color: Colors.white.withValues(alpha: 0.92),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    _statusPill(),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: <Widget>[
                    Text(
                      'CARD HOLDER',
                      style: TextStyle(
                        fontSize: 7,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1,
                        color: Colors.white.withValues(alpha: 0.55),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        _nama.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          color: Colors.white.withValues(alpha: 0.9),
                        ),
                      ),
                    ),
                    Icon(
                      Icons.flip_rounded,
                      size: 13,
                      color: Colors.white.withValues(alpha: 0.75),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'KETUK UNTUK DETAIL',
                      style: TextStyle(
                        fontSize: 7,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                        color: Colors.white.withValues(alpha: 0.6),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBack() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.border),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppColors.textPrimary.withValues(alpha: 0.16),
            blurRadius: 22,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: <Widget>[
          Container(height: 34, color: const Color(0xFF1F2430)),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      const Icon(
                        Icons.badge_outlined,
                        size: 14,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 5),
                      const Text(
                        'DATA KARYAWAN',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.2,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        widget.companyCode,
                        style: const TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      child: LayoutBuilder(
                        builder: (
                          BuildContext context,
                          BoxConstraints constraints,
                        ) {
                          final double lebar =
                              (constraints.maxWidth - 10) / 2;
                          return Wrap(
                            spacing: 10,
                            runSpacing: 7,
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
                  const SizedBox(height: 8),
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
                        minimumSize: const Size.fromHeight(38),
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
          color: Colors.white,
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

  Widget _chipEmas() {
    return Container(
      width: 30,
      height: 22,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: <Color>[Color(0xFFF3D9A4), Color(0xFFD9B36C)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          for (int i = 0; i < 3; i++)
            Container(
              height: 1,
              margin: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
              color: const Color(0xFF8C6D2F).withValues(alpha: 0.55),
            ),
        ],
      ),
    );
  }

  Widget _statusPill() {
    final bool aktif = _item.statusAktif;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: aktif
                  ? const Color(0xFF7BE0AD)
                  : const Color(0xFFFF9B9B),
            ),
          ),
          const SizedBox(width: 4),
          Text(
            aktif ? 'AKTIF' : 'NONAKTIF',
            style: const TextStyle(
              fontSize: 8,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.4,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}
