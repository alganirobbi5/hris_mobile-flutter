import 'package:flutter/material.dart';

import '../services/notif_badge_service.dart';
import '../theme/app_theme.dart';

/// Titik merah di pojok kiri atas ikon fitur selama masih ada data baru.
class BadgeDot extends StatelessWidget {
  const BadgeDot({
    super.key,
    required this.fitur,
    required this.child,
    this.size = 10,
  });

  final String fitur;
  final Widget child;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (fitur.isEmpty) return child;
    return ValueListenableBuilder<Set<String>>(
      valueListenable: NotifBadgeService.unread,
      builder: (BuildContext context, Set<String> unread, Widget? _) {
        final bool ada = unread.contains(fitur);
        return Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: <Widget>[
            child,
            if (ada)
              Positioned(
                top: -3,
                left: -3,
                child: Semantics(
                  label: 'Ada data baru',
                  child: Container(
                    width: size,
                    height: size,
                    decoration: BoxDecoration(
                      color: AppColors.danger,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 1.5),
                      boxShadow: <BoxShadow>[
                        BoxShadow(
                          color: AppColors.danger.withValues(alpha: 0.45),
                          blurRadius: 5,
                          offset: const Offset(0, 1),
                        ),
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
}
