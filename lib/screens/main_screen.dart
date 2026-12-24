import 'dart:async';

import 'package:flutter/material.dart';

import '../services/absen_polling_service.dart';
import '../services/app_session.dart';
import '../services/birthday_service.dart';
import '../services/notif_badge_service.dart';
import '../services/company_profile.dart';
import '../services/leave_balance.dart';
import '../services/notification_service.dart';
import '../services/pengumuman_service.dart';
import '../widgets/birthday_surprise_dialog.dart';
import '../widgets/dashboard_identity_badges.dart';
import '../widgets/glass_bottom_nav.dart';
import 'absen_screen.dart';
import 'layanan_cuti_screen.dart';
import 'menu_lainnya_screen.dart';
import 'pengumuman_screen.dart';
import 'room_chat_screen.dart';
import 'settings_screen.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key, this.initialIndex = 2});

  final int initialIndex;

  static void pindahKePengumuman(BuildContext context) {
    context.findAncestorStateOfType<_MainScreenState>()?._goToPengumuman();
  }

  @override
  State<MainScreen> createState() => _MainScreenState();
}

typedef _AksesNavigasi = ({
  bool isHr,
  bool isLeader,
  bool tampilPersetujuan,
  bool isSuperAdmin,
});

class _MainScreenState extends State<MainScreen> with WidgetsBindingObserver {
  int _currentIndex = 2;
  late final Future<_AksesNavigasi> _aksesFuture;
  PageController? _pageController;
  Timer? _pollingTimer;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex.clamp(0, 4);
    WidgetsBinding.instance.addObserver(this);
    _aksesFuture = _loadAkses();
    _startPolling();
    BirthdayService.surprise.addListener(_onBirthdaySurprise);
    if (BirthdayService.surprise.value != null) _onBirthdaySurprise();
  }

  void _onBirthdaySurprise() {
    final BirthdayPerson? person = BirthdayService.surprise.value;
    if (person == null || !mounted) return;
    BirthdayService.surprise.value = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      BirthdaySurpriseDialog.show(context, person);
    });
  }

  Future<void> _startPolling() async {
    await AppNotificationService.initialize();
    await CompanyProfile.load();
    await CompanyProfile.fetch();
    await AbsenPollingService.loadSeen();
    await _aksesFuture;
    if (!mounted) return;
    _pollingTimer?.cancel();
    _pollingTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => AbsenPollingService.pollOnce(),
    );
    AbsenPollingService.pollOnce();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      AbsenPollingService.pollOnce();
      BirthdayService.checkAndShowSurprise();
      PengumumanService.notifyPerubahan();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    BirthdayService.surprise.removeListener(_onBirthdaySurprise);
    _pollingTimer?.cancel();
    _pageController?.dispose();
    super.dispose();
  }

  Future<_AksesNavigasi> _loadAkses() async {
    try {
      final String? role = await AppSession.resolveRole();
      await AppSession.refreshLeaderStatus();
      final bool isHr = AppSession.isHrRole(role);
      return (
        isHr: isHr,
        isLeader: AppSession.isLeaveLeader,
        tampilPersetujuan: isHr || AppSession.isLeaveLeader,
        isSuperAdmin: AppSession.isSuperAdmin,
      );
    } catch (_) {
      return (
        isHr: false,
        isLeader: false,
        tampilPersetujuan: false,
        isSuperAdmin: false,
      );
    }
  }

  void _goToPengumuman() {
    _goToPage(0);
  }

  static const Map<int, String> _fiturPerTab = <int, String>{
    0: 'pengumuman',
    1: 'cuti',
    2: 'absen',
    3: 'chat',
  };

  void _goToPage(int index) {
    final String? fitur = _fiturPerTab[index];
    if (fitur != null) NotifBadgeService.tandaiDibaca(fitur);
    if (!AppSession.isSuperAdmin && index == 1) {
      LeaveBalanceService.refresh();
    }
    if (index == _currentIndex) return;
    final int indexSebelumnya = _currentIndex;
    setState(() => _currentIndex = index);
    if (index == 0) {
      PengumumanService.notifyPerubahan();
    }
    if ((index - indexSebelumnya).abs() > 1) {
      _pageController?.jumpToPage(index);
      return;
    }
    _pageController?.animateToPage(
      index,
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOutCubic,
    );
  }

  List<Widget> _screens(_AksesNavigasi akses) {
    if (akses.isSuperAdmin) {
      return <Widget>[
        const PengumumanScreen(),
        const SettingsScreen(isHr: false, canApprove: false, isSuperAdmin: true),
      ];
    }
    return <Widget>[
      const PengumumanScreen(),
      const LayananCutiScreen(),
      const AbsenScreen(),
      const RoomChatScreen(),
      if (akses.isHr)
        SettingsScreen(
          isHr: true,
          canApprove: true,
        )
      else
        MenuLainnyaScreen(
          canApprove: akses.tampilPersetujuan,
          isLeader: akses.isLeader,
        ),
    ];
  }

  List<AppNavItem> _navItems(_AksesNavigasi akses) {
    if (akses.isSuperAdmin) {
      return const <AppNavItem>[
        AppNavItem(
          icon: Icons.campaign_outlined,
          activeIcon: Icons.campaign_rounded,
          label: 'Pengumuman',
        ),
        AppNavItem(
          icon: Icons.person_outline_rounded,
          activeIcon: Icons.person_rounded,
          label: 'Profile',
        ),
      ];
    }
    return <AppNavItem>[
      const AppNavItem(
        icon: Icons.campaign_outlined,
        activeIcon: Icons.campaign_rounded,
        label: 'Pengumuman',
        fitur: 'pengumuman',
      ),
      const AppNavItem(
        icon: Icons.event_available_outlined,
        activeIcon: Icons.event_available_rounded,
        label: 'Cuti & Izin',
        fitur: 'cuti',
      ),
      const AppNavItem(
        icon: Icons.photo_camera_outlined,
        activeIcon: Icons.photo_camera_rounded,
        label: 'Absen',
        fitur: 'absen',
      ),
      const AppNavItem(
        icon: Icons.forum_outlined,
        activeIcon: Icons.forum_rounded,
        label: 'Room Chat',
        fitur: 'chat',
      ),
      if (akses.isHr)
        const AppNavItem(
          icon: Icons.person_outline_rounded,
          activeIcon: Icons.person_rounded,
          label: 'Profile',
        )
      else
        const AppNavItem(
          icon: Icons.person_outline_rounded,
          activeIcon: Icons.person_rounded,
          label: 'Profile',
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_AksesNavigasi>(
      future: _aksesFuture,
      builder: (
        BuildContext context,
        AsyncSnapshot<_AksesNavigasi> snapshot,
      ) {
        final _AksesNavigasi akses = snapshot.data ??
            const (
              isHr: false,
              isLeader: false,
              tampilPersetujuan: false,
              isSuperAdmin: false,
            );
        final List<Widget> screens = _screens(akses);
        final List<AppNavItem> navItems = _navItems(akses);
        final int index = _currentIndex < screens.length ? _currentIndex : 0;
        final PageController pageController =
            _pageController ??= PageController(initialPage: index);

        return Scaffold(
          extendBody: true,
          body: Stack(
            children: [
              PageView(
                controller: pageController,
                physics: const NeverScrollableScrollPhysics(),
                onPageChanged: (int pageIndex) {
                  if (pageIndex != _currentIndex) {
                    setState(() => _currentIndex = pageIndex);
                  }
                },
                children: <Widget>[
                  for (int i = 0; i < screens.length; i++)
                    _KeepAlivePage(
                      child: _PageTransition(
                        controller: pageController,
                        index: i,
                        child: screens[i],
                      ),
                    ),
                ],
              ),
              if (index != screens.length - 1) DashboardIdentityBadges(),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: GlassBottomNav(
                  currentIndex: index,
                  onTap: _goToPage,
                  items: navItems,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _KeepAlivePage extends StatefulWidget {
  const _KeepAlivePage({required this.child});

  final Widget child;

  @override
  State<_KeepAlivePage> createState() => _KeepAlivePageState();
}

class _KeepAlivePageState extends State<_KeepAlivePage>
    with AutomaticKeepAliveClientMixin<_KeepAlivePage> {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

/// Transisi antar halaman: fade + skala + sedikit naik, bukan slide
/// horizontal biasa.
class _PageTransition extends StatelessWidget {
  const _PageTransition({
    required this.controller,
    required this.index,
    required this.child,
  });

  final PageController controller;
  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      child: child,
      builder: (BuildContext context, Widget? child) {
        final double halaman =
            controller.hasClients && controller.position.haveDimensions
                ? (controller.page ?? controller.initialPage.toDouble())
                : controller.initialPage.toDouble();
        final double jarak = (halaman - index).abs().clamp(0.0, 1.0);
        return Opacity(
          opacity: 1 - 0.45 * jarak,
          child: Transform.translate(
            offset: Offset(0, 18 * jarak),
            child: Transform.scale(
              scale: 1 - 0.06 * jarak,
              child: child,
            ),
          ),
        );
      },
    );
  }
}

