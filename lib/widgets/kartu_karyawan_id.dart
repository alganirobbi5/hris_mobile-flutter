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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Container(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.07),
              border: Border(
                bottom: BorderSide(color: AppColors.border),
              ),
            ),
            child: Row(
              children: <Widget>[
                Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: const Icon(
                    Icons.badge_outlined,
                    size: 15,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.companyName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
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
          ),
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
                      border: Border.all(color: AppColors.border, width: 1.4),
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
                        if (_item.divisi.trim().isNotEmpty)
                          _barisInfo(
                            Icons.apartment_rounded,
                            _item.divisi,
                          ),
                        if (_item.departemen.trim().isNotEmpty)
                          _barisInfo(
                            Icons.business_outlined,
                            _item.departemen,
                          ),
                        if (_item.mobileNo.trim().isNotEmpty)
                          _barisInfo(
                            Icons.phone_outlined,
                            _item.mobileNo,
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
              children: <Widget>[
                Flexible(
                  child: Text(
                    'ID #$_idKartu',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                _statusPill(),
                const SizedBox(width: 8),
                Icon(
                  Icons.flip_rounded,
                  size: 13,
                  color: AppColors.textSecondary.withValues(alpha: 0.8),
                ),
                const SizedBox(width: 4),
                const Flexible(
                  child: Text(
                    'KETUK UNTUK DETAIL',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 7.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                      color: AppColors.textSecondary,
                    ),
                  ),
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
            child: Row(
              children: <Widget>[
                const Text(
                  'DATA KARYAWAN',
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.2,
                    color: Colors.white,
                  ),
                ),
                const Spacer(),
                Text(
                  widget.companyCode,
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    color: Colors.white.withValues(alpha: 0.8),
                  ),
                ),
              ],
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
                        builder: (
                          BuildContext context,
                          BoxConstraints constraints,
                        ) {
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
                      onPressed:
                          _item.mobileNo.trim().isEmpty ? null : widget.onChat,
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

  Widget _statusPill() {
    final bool aktif = _item.statusAktif;
    final Color warna = aktif ? AppColors.success : AppColors.danger;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: warna.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: warna.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(shape: BoxShape.circle, color: warna),
          ),
          const SizedBox(width: 4),
          Text(
            aktif ? 'AKTIF' : 'NONAKTIF',
            style: TextStyle(
              fontSize: 8,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.4,
              color: warna,
            ),
          ),
        ],
      ),
    );
  }
}
