import 'dart:async';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'screens/login_screen.dart';
import 'screens/main_screen.dart';
import 'services/app_session.dart';
import 'services/birthday_service.dart';
import 'services/notif_badge_service.dart';
import 'services/notification_service.dart';
import 'theme/app_theme.dart';
import 'widgets/app_toast.dart';

void main() async {
  await runZonedGuarded(() async {
    WidgetsFlutterBinding.ensureInitialized();

    FlutterError.onError = (FlutterErrorDetails details) {
      FlutterError.presentError(details);
      debugPrint('FlutterError: ${details.exceptionAsString()}');
      debugPrintStack(stackTrace: details.stack);
    };

    PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
      debugPrint('PlatformDispatcher error: $error');
      debugPrintStack(stackTrace: stack);
      return true;
    };

    try {
      await initializeDateFormatting('id_ID', null);
    } catch (e, s) {
      debugPrint('Gagal inisialisasi locale id_ID: $e');
      debugPrintStack(stackTrace: s);
    }

    try {
      await AppNotificationService.initialize();
    } catch (e, s) {
      debugPrint('Gagal inisialisasi notifikasi: $e');
      debugPrintStack(stackTrace: s);
    }

    SharedPreferences? prefs;
    try {
      prefs = await SharedPreferences.getInstance();
    } catch (e, s) {
      debugPrint('Gagal memuat SharedPreferences: $e');
      debugPrintStack(stackTrace: s);
    }

    try {
      await NotifBadgeService.load();
    } catch (e) {
      debugPrint('Gagal memuat badge notifikasi: $e');
    }

    bool isLoggedIn = false;
    try {
      isLoggedIn = await AppSession.verifikasiSesiAwal(prefs: prefs);
    } catch (e, s) {
      debugPrint('Gagal verifikasi sesi awal: $e');
      debugPrintStack(stackTrace: s);
    }

    if (isLoggedIn) {
      unawaited(BirthdayService.checkAndShowSurprise().catchError((Object e, StackTrace s) {
        debugPrint('Gagal cek ulang tahun: $e');
        debugPrintStack(stackTrace: s);
      }));
    }

    runApp(HrisApp(isLoggedIn: isLoggedIn));
  }, (Object error, StackTrace stack) {
    debugPrint('Uncaught zone error: $error');
    debugPrintStack(stackTrace: stack);
  });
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
        final Widget content = child ?? const SizedBox.shrink();
        final Widget appContent = kIsWeb
            ? LayoutBuilder(
                builder: (BuildContext context, BoxConstraints constraints) {
                  if (constraints.maxWidth <= 600) return content;
                  return ColoredBox(
                    color: const Color(0xFFF1F5F9),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 540),
                        child: Container(
                          margin: const EdgeInsets.symmetric(vertical: 24),
                          clipBehavior: Clip.antiAlias,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(24),
                            boxShadow: const <BoxShadow>[
                              BoxShadow(
                                color: Color(0x140F172A),
                                blurRadius: 24,
                                offset: Offset(0, 8),
                              ),
                            ],
                          ),
                          child: content,
                        ),
                      ),
                    ),
                  );
                },
              )
            : content;

        return Overlay(
          initialEntries: <OverlayEntry>[
            OverlayEntry(
              builder: (BuildContext context) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  final OverlayState overlay = Overlay.of(context);
                  AppToast.attach(overlay);
                });
                return appContent;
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
