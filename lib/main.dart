import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'screens/login_screen.dart';
import 'screens/main_screen.dart';
import 'services/app_session.dart';
import 'services/birthday_service.dart';
import 'services/notification_service.dart';
import 'theme/app_theme.dart';
import 'widgets/app_toast.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('id_ID', null);
  await AppNotificationService.initialize();

  final SharedPreferences prefs = await SharedPreferences.getInstance();
  final bool isLoggedIn = await AppSession.verifikasiSesiAwal(prefs: prefs);

  if (isLoggedIn) {
    BirthdayService.checkAndNotify();
  }

  runApp(HrisApp(isLoggedIn: isLoggedIn));
}

final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

class HrisApp extends StatelessWidget {
  const HrisApp({super.key, required this.isLoggedIn});

  final bool isLoggedIn;

  @override
  Widget build(BuildContext context) {
    AppSession.navigatorKey = appNavigatorKey;
    return MaterialApp(
      title: 'HRIS Mobile',
      debugShowCheckedModeBanner: false,
      navigatorKey: appNavigatorKey,
      theme: AppTheme.light,
      builder: (BuildContext context, Widget? child) {
        return Overlay(
          initialEntries: <OverlayEntry>[
            OverlayEntry(
              builder: (BuildContext context) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  final OverlayState overlay = Overlay.of(context);
                  AppToast.attach(overlay);
                });
                return child ?? const SizedBox.shrink();
              },
            ),
          ],
        );
      },
      routes: <String, WidgetBuilder>{
        '/login': (_) => const LoginScreen(),
      },
      home: isLoggedIn ? const MainScreen() : const LoginScreen(),
    );
  }
}
