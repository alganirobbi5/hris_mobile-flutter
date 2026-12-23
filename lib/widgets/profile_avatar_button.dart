import 'dart:convert';

import 'package:flutter/material.dart';

import '../services/app_session.dart';
import '../services/profile_avatar_store.dart';
import '../theme/app_theme.dart';
import '../screens/profil_screen.dart';

class ProfileAvatarButton extends StatefulWidget {
  const ProfileAvatarButton({
    super.key,
    this.standalone = true,
    this.interactive = true,
    this.size = 44,
  });

  final bool standalone;

  /// Jika false, avatar hanya ditampilkan tanpa membuka halaman profil.
  final bool interactive;

  /// Diameter avatar.
  final double size;

  @override
  State<ProfileAvatarButton> createState() => _ProfileAvatarButtonState();
}

class _ProfileAvatarButtonState extends State<ProfileAvatarButton> {
  String? _avatarSource;
  ImageProvider? _avatarProvider;
  String _initials = '';

  @override
  void initState() {
    super.initState();
    _load();
    ProfileAvatarStore.revision.addListener(_load);
  }

  @override
  void dispose() {
    ProfileAvatarStore.revision.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final int? userId = await AppSession.resolveUserId();
    final String? image = await ProfileAvatarStore.loadImage(userId);
    final String name = (AppSession.name ?? AppSession.username ?? '').trim();
    final List<String> parts = name.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    final String initials = parts.isEmpty
        ? '?'
        : parts.length == 1
            ? parts.first.substring(0, 1).toUpperCase()
            : '${parts.first.substring(0, 1)}${parts.last.substring(0, 1)}'
                .toUpperCase();
    ImageProvider? provider;
    if (image != null && image.isNotEmpty) {
      if (image.startsWith('data:image/')) {
        final int comma = image.indexOf(',');
        if (comma > 0) {
          try {
            provider = MemoryImage(base64Decode(image.substring(comma + 1)));
          } catch (_) {
            provider = null;
          }
        }
      } else {
        provider = NetworkImage(image);
      }
    }
    if (!mounted) return;
    if (_avatarSource == image && _initials == initials) return;
    setState(() {
      _avatarSource = image;
      _avatarProvider = provider;
      _initials = initials;
    });
  }

  Widget _avatarContent() {
    final ImageProvider? provider = _avatarProvider;
    if (provider != null) {
      return Image(
        image: provider,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => Text(_initials),
      );
    }
    return Text(_initials);
  }

  @override
  Widget build(BuildContext context) {
    final Widget avatar = Container(
      width: widget.size,
      height: widget.size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.surface.withValues(alpha: 0.92),
        border: Border.all(color: AppColors.border, width: 1.4),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.18),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      child: DefaultTextStyle(
        style: TextStyle(
          fontSize: widget.size * 0.32,
          fontWeight: FontWeight.w800,
          color: AppColors.primary,
        ),
        child: _avatarContent(),
      ),
    );
    final Widget badge = Material(
      color: Colors.transparent,
      child: Semantics(
        button: widget.interactive,
        label: 'Profil',
        child: widget.interactive
            ? InkWell(
                onTap: () {
                  Navigator.of(context).push<void>(
                    MaterialPageRoute<void>(
                      builder: (_) => const ProfilScreen(),
                    ),
                  );
                },
                customBorder: const CircleBorder(),
                child: avatar,
              )
            : avatar,
      ),
    );
    if (!widget.standalone) return badge;
    final double top = MediaQuery.of(context).padding.top;
    return Positioned(top: top + 10, right: 16, child: badge);
  }
}
