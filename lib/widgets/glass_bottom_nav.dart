import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import 'badge_dot.dart';

class AppNavItem {
  const AppNavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    this.fitur = '',
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;

  /// Kunci fitur untuk pin merah (lihat NotifBadgeService).
  final String fitur;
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
                  child: Row(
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
                ),
              ),
            ),
          ),
          if (_tampilTombolTengah)
            Positioned.fill(
              child: Align(
                alignment: Alignment.bottomCenter,
            child: OverflowBox(
              maxWidth: double.infinity,
              maxHeight: double.infinity,
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 22),
                child: _TombolAbsenTengah(

                      item: items[tombolTengahIndex],
                      selected: currentIndex == tombolTengahIndex,
                      onTap: () {
                        HapticFeedback.lightImpact();
                        onTap(tombolTengahIndex);
                      },
                    ),
                  ),
                ),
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
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Semantics(
        button: true,
        selected: selected,
        label: item.label,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            AnimatedContainer(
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
                child: BadgeDot(
                  key: ValueKey<bool>(selected),
                  fitur: item.fitur,
                  size: 11,
                  child: Icon(
                    selected ? item.activeIcon : item.icon,
                    size: 27,
                    color: selected ? Colors.white : AppColors.primary,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              item.label,
              style: TextStyle(
                fontSize: 9,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                color: selected ? AppColors.textPrimary : AppColors.textSecondary,
              ),
            ),
          ],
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
    final Color iconColor = selected
        ? AppColors.primary
        : AppColors.textSecondary.withValues(alpha: 0.9);
    final Color labelColor = selected
        ? AppColors.textPrimary
        : AppColors.textSecondary.withValues(alpha: 0.85);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (tengah)
            const SizedBox(height: 34)
          else
            Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                width: selected ? 40 : 34,
                height: selected ? 30 : 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected
                      ? AppColors.primary.withValues(alpha: 0.12)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: BadgeDot(
                  fitur: item.fitur,
                  child: Icon(
                    selected ? item.activeIcon : item.icon,
                    size: selected ? (ringkas ? 20 : 22) : (ringkas ? 18 : 20),
                    color: iconColor,
                  ),
                ),
              ),
            ),
          const SizedBox(height: 2),
          if (!tengah)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: ringkas ? 8 : 9,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    letterSpacing: ringkas ? -0.4 : -0.2,
                    color: labelColor,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
