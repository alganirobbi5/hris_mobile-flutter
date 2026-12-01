import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'glass_back_button.dart';

class GlassAppBar extends StatefulWidget implements PreferredSizeWidget {
  const GlassAppBar({
    super.key,
    required this.title,
    this.actions = const <Widget>[],
    this.leading,
    this.showBackButton = true,
    this.subtitle,
  });

  final Widget title;
  final List<Widget> actions;
  final Widget? leading;
  final bool showBackButton;
  final Widget? subtitle;

  static const double _height = 88;

  @override
  Size get preferredSize => const Size.fromHeight(_height);

  @override
  State<GlassAppBar> createState() => _GlassAppBarState();
}

class _GlassAppBarState extends State<GlassAppBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _stroke = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  );

  @override
  void initState() {
    super.initState();
    if (Platform.environment['FLUTTER_TEST'] != 'true') {
      _stroke.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _stroke.dispose();
    super.dispose();
  }

  Widget _animatedStroke() {
    return AnimatedBuilder(
      animation: _stroke,
      builder: (BuildContext context, Widget? child) {
        final double t = _stroke.value;
        return Stack(
          children: <Widget>[
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                height: 3,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment(t * 2 - 1, 0),
                    end: Alignment(t * 2 + 1, 0),
                    colors: <Color>[
                      Colors.transparent,
                      AppColors.primary.withValues(alpha: 0.35 + 0.5 * t),
                      AppColors.blue.withValues(alpha: 0.9),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              top: 12,
              bottom: 4,
              child: Container(
                width: 2,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[
                      Colors.transparent,
                      AppColors.primary.withValues(alpha: 0.15 + 0.5 * t),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              right: 0,
              top: 12,
              bottom: 4,
              child: Container(
                width: 2,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[
                      Colors.transparent,
                      AppColors.blue.withValues(alpha: 0.15 + 0.5 * (1 - t)),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final double top = MediaQuery.of(context).padding.top;
    Widget? effectiveLeading = widget.leading;
    if (effectiveLeading == null &&
        widget.showBackButton &&
        Navigator.of(context).canPop()) {
      effectiveLeading = const GlassBackButton();
    }
    return Semantics(
      header: true,
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(
          bottom: Radius.circular(26),
        ),
        child: Stack(
          children: <Widget>[
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
                child: Container(
                  height: GlassAppBar._height + top,
                  padding: EdgeInsets.only(top: top),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: <Color>[
                        AppColors.primary.withValues(alpha: 0.16),
                        AppColors.blue.withValues(alpha: 0.10),
                        Colors.white.withValues(alpha: 0.52),
                      ],
                      stops: const <double>[0.0, 0.45, 1.0],
                    ),
                    border: Border(
                      bottom: BorderSide(
                        color: AppColors.primary.withValues(alpha: 0.12),
                        width: 1,
                      ),
                    ),
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: AppColors.primary.withValues(alpha: 0.08),
                        blurRadius: 18,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      children: <Widget>[
                        if (effectiveLeading != null) ...<Widget>[
                          effectiveLeading,
                          const SizedBox(width: 12),
                        ],
                        Expanded(
                          child: DefaultTextStyle(
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.4,
                              color: AppColors.textPrimary,
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                widget.title,
                                if (widget.subtitle != null) ...<Widget>[
                                  const SizedBox(height: 3),
                                  DefaultTextStyle(
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textSecondary,
                                    ),
                                    child: widget.subtitle!,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        ...widget.actions,
                        const SizedBox(width: 4),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Positioned.fill(child: _animatedStroke()),
          ],
        ),
      ),
    );
  }
}
