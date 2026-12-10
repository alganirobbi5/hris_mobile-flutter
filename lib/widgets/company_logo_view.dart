import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../services/company_profile.dart';
import '../theme/app_theme.dart';

/// Logo perusahaan dari profil perusahaan (data URI atau URL).
///
/// Sumbernya sama dengan yang dipakai halaman profil perusahaan, sehingga
/// logo yang dipasang HR tampil konsisten di layar mana pun.
class CompanyLogoView extends StatefulWidget {
  const CompanyLogoView({
    super.key,
    this.fit = BoxFit.contain,
    this.padding = EdgeInsets.zero,
    this.showLoading = true,
  });

  final BoxFit fit;
  final EdgeInsetsGeometry padding;
  final bool showLoading;

  @override
  State<CompanyLogoView> createState() => _CompanyLogoViewState();
}

class _CompanyLogoViewState extends State<CompanyLogoView> {
  String _logo = '';
  bool _memuat = true;
  bool _sudahCobaFetch = false;

  @override
  void initState() {
    super.initState();
    _muat();
    CompanyProfile.revision.addListener(_muat);
  }

  @override
  void dispose() {
    CompanyProfile.revision.removeListener(_muat);
    super.dispose();
  }

  Future<void> _muat() async {
    CompanyProfileData data = await CompanyProfile.load();
    if (!mounted) return;
    setState(() {
      _logo = data.logo.trim();
      _memuat = false;
    });
    if (_logo.isEmpty && !_sudahCobaFetch) {
      _sudahCobaFetch = true;
      await CompanyProfile.fetch();
      if (!mounted) return;
      data = await CompanyProfile.load();
      if (!mounted) return;
      setState(() => _logo = data.logo.trim());
    }
  }

  Widget _fallback() {
    return const Center(
      child: Icon(
        Icons.business_rounded,
        size: 40,
        color: AppColors.primary,
      ),
    );
  }

  Widget _isi() {
    final String logo = _logo.trim();
    if (logo.startsWith('data:image/')) {
      final int comma = logo.indexOf(',');
      if (comma > 0) {
        try {
          final Uint8List bytes = base64Decode(logo.substring(comma + 1));
          return Image.memory(
            bytes,
            fit: widget.fit,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) => _fallback(),
          );
        } catch (_) {
          // lanjut ke fallback
        }
      }
    }
    if (logo.startsWith('http://') || logo.startsWith('https://')) {
      return Image.network(
        logo,
        fit: widget.fit,
        errorBuilder: (_, _, _) => _fallback(),
      );
    }
    return _fallback();
  }

  @override
  Widget build(BuildContext context) {
    if (_memuat && widget.showLoading && _logo.isEmpty) {
      return const Center(
        child: SizedBox(
          width: 26,
          height: 26,
          child: CircularProgressIndicator(
            strokeWidth: 2.4,
            color: AppColors.primary,
          ),
        ),
      );
    }
    return Padding(padding: widget.padding, child: _isi());
  }
}
