import 'package:flutter/material.dart';

import '../services/company_profile.dart';
import 'company_logo_badge.dart';
import 'profile_avatar_button.dart';

class DashboardIdentityBadges extends StatefulWidget {
  const DashboardIdentityBadges({super.key, this.showProfile = true});

  /// Profil bisa disembunyikan dari header, mis. di halaman Settings yang
  /// menampilkan kartu profil di dalam halaman.
  final bool showProfile;

  @override
  State<DashboardIdentityBadges> createState() =>
      _DashboardIdentityBadgesState();
}

class _DashboardIdentityBadgesState extends State<DashboardIdentityBadges> {
  String _companyName = CompanyProfile.current.name;

  @override
  void initState() {
    super.initState();
    _load();
    CompanyProfile.revision.addListener(_load);
  }

  @override
  void dispose() {
    CompanyProfile.revision.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final CompanyProfileData data = await CompanyProfile.load();
    if (!mounted) return;
    setState(() => _companyName = data.name.trim());
  }

  @override
  Widget build(BuildContext context) {
    final double top = MediaQuery.of(context).padding.top;
    return Positioned(
      top: top + 10,
      right: 16,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 200),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const CompanyLogoBadge(standalone: false),
                if (widget.showProfile) ...<Widget>[
                  const SizedBox(width: 8),
                  const ProfileAvatarButton(standalone: false),
                ],
              ],
            ),
            const SizedBox(height: 4),
            Text(
              _companyName,
              textAlign: TextAlign.right,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: Color(0xFF334155),
                shadows: <Shadow>[
                  Shadow(
                    color: Color(0xB3FFFFFF),
                    blurRadius: 4,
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
