import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';

class AppNavItem {
  const AppNavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
}

class GlassBottomNav extends StatelessWidget {
  const GlassBottomNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.items,
  });

  static const int tombolTengahIndex = 2;
  static const double tombolTengahDiameter = 58;

  final int currentIndex;
  final ValueChanged<int> onTap;
  final List<AppNavItem> items;

  bool get _tampilTombolTengah =>
      items.length == 5 && items[tombolTengahIndex].label == 'Absen';

  @override
  Widget build(BuildContext context) {
    final double bottomInset = MediaQuery.of(context).padding.bottom;

    final bool ringkas = items.length > 5;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        ringkas ? 6 : 18,
        _tampilTombolTengah ? 32 : 0,
        ringkas ? 6 : 18,
        12 + bottomInset,
      ),
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.bottomCenter,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(32),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.10),
                  blurRadius: 30,
                  offset: const Offset(0, 12),
                ),
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(32),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
                child: Container(
                  height: 68,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Colors.white.withValues(alpha: 0.34),
                        Colors.white.withValues(alpha: 0.14),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(32),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.35),
                      width: 1,
                    ),
                  ),
                  child: LayoutBuilder(
                    builder: (BuildContext context, BoxConstraints constraints) {
                      final double itemWidth = constraints.maxWidth / items.length;
                      return Stack(
                        children: [
                          AnimatedPositioned(
                            duration: const Duration(milliseconds: 380),
                            curve: Curves.easeOutCubic,
                            left: currentIndex * itemWidth + 4,
                            top: 7,
                            bottom: 7,
                            width: itemWidth - 8,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: AppColors.primaryGradient,
                                borderRadius: BorderRadius.circular(24),
                                boxShadow: [
                                  BoxShadow(
                                    color: AppColors.primary.withValues(
                                      alpha: 0.38,
                                    ),
                                    blurRadius: 14,
                                    offset: const Offset(0, 5),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          Row(
                            children: [
                              for (int i = 0; i < items.length; i++)
                                Expanded(
                                  child: _NavButton(
                                    item: items[i],
                                    ringkas: ringkas,
                                    selected: i == currentIndex,
                                    tengah: _tampilTombolTengah &&
                                        i == tombolTengahIndex,
                                    onTap: () {
                                      HapticFeedback.lightImpact();
                                      onTap(i);
                                    },
                                  ),
                                ),
                            ],
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
          if (_tampilTombolTengah)
            Positioned(
              bottom: 42,
              child: _TombolAbsenTengah(
                item: items[tombolTengahIndex],
                selected: currentIndex == tombolTengahIndex,
                onTap: () {
                  HapticFeedback.lightImpact();
                  onTap(tombolTengahIndex);
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _TombolAbsenTengah extends StatelessWidget {
  const _TombolAbsenTengah({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final AppNavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeOutCubic,
          width: GlassBottomNav.tombolTengahDiameter,
          height: GlassBottomNav.tombolTengahDiameter,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: selected ? AppColors.primaryGradient : null,
            color: selected ? null : AppColors.surface,
            border: selected
                ? null
                : Border.all(
                    color: AppColors.primary.withValues(alpha: 0.32),
                    width: 2,
                  ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: selected
                    ? AppColors.primary.withValues(alpha: 0.42)
                    : Colors.black.withValues(alpha: 0.12),
                blurRadius: selected ? 18 : 10,
                offset: Offset(0, selected ? 6 : 3),
              ),
            ],
          ),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
            child: Icon(
              selected ? item.activeIcon : item.icon,
              key: ValueKey<bool>(selected),
              size: 27,
              color: selected ? Colors.white : AppColors.primary,
            ),
          ),
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.item,
    required this.ringkas,
    required this.selected,
    required this.tengah,
    required this.onTap,
  });

  final AppNavItem item;
  final bool ringkas;
  final bool selected;
  final bool tengah;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: selected ? 1 : 0),
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
        builder: (BuildContext context, double t, Widget? child) {
          final Color color = Color.lerp(
            AppColors.textSecondary.withValues(alpha: 0.9),
            Colors.white,
            t,
          )!;

          return Column(
            mainAxisAlignment:
                tengah ? MainAxisAlignment.end : MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (tengah)
                const SizedBox(height: 30)
              else
                Center(
                  child: Icon(
                    selected ? item.activeIcon : item.icon,
                    size: (ringkas ? 19 : 22) + 2 * t,
                    color: color,
                  ),
                ),
              const SizedBox(height: 3),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  ringkas ? 0 : 2,
                  0,
                  ringkas ? 0 : 2,
                  tengah ? 8 : 0,
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    item.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: ringkas ? 8.5 : 10,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      letterSpacing: ringkas ? -0.4 : -0.1,
                      color: color,
                    ),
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
