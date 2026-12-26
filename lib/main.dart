import 'dart:io' show Platform;

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart' show GoogleFonts;

import 'core/config.dart';
import 'core/theme.dart';
import 'data/live.dart';
import 'data/action_log.dart';
import 'data/auth.dart';
import 'data/push.dart';
import 'data/settings.dart';
import 'data/store.dart';
import 'screens/call/request_screen.dart';
import 'screens/activity/activity_screen.dart';
import 'screens/agents/agents_screen.dart';
import 'screens/auth/auth_screens.dart';
import 'screens/overview/overview_screen.dart';
import 'screens/profile/profile_screen.dart';
import 'ui/nav.dart';
import 'ui/template/app_shell.dart';
import 'ui/toast.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Inter ships with the app (assets/google_fonts), so it never needs downloading.
  GoogleFonts.config.allowRuntimeFetching = false;
  await Settings.instance.load();
  try {
    final info = DeviceInfoPlugin();
    Config.onEmulator = Platform.isIOS
        ? !(await info.iosInfo).isPhysicalDevice
        : !(await info.androidInfo).isPhysicalDevice;
  } catch (_) {}
  // Open straight into the account from the saved copy: people stay signed in.
  await Auth.instance.restore();
  await ActionLog.instance.load();
  Store.instance.onRings = Push.instance.onRings;
  runApp(const AssentryApp());
}

class AssentryApp extends StatefulWidget {
  const AssentryApp({super.key});
  @override
  State<AssentryApp> createState() => _AssentryAppState();
}

class _AssentryAppState extends State<AssentryApp> with WidgetsBindingObserver {
  String? _personId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Settings.instance.addListener(_applyTheme);
    Auth.instance.addListener(_onAuth);
    _applyTheme(force: true);
    _onAuth();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    Settings.instance.removeListener(_applyTheme);
    Auth.instance.removeListener(_onAuth);
    super.dispose();
  }

  // "Match phone" follows the phone's light and dark setting as it changes.
  @override
  void didChangePlatformBrightness() => _applyTheme();

  // Coming back from the phone's own settings, where the notification
  // permission may have been turned on or off: take it again and tell the
  // service where this phone is. Both the card on Overview and the switch in
  // Settings lead out to those settings, so this is checked for the whole app
  // rather than on the one screen.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !Auth.instance.signedIn) return;
    Push.instance.refreshStatus().then((_) => Push.instance.register());
  }

  void _applyTheme({bool force = false}) {
    final brightness =
        WidgetsBinding.instance.platformDispatcher.platformBrightness;
    final next = Palette.resolve(Settings.instance.theme, brightness);
    if (!force && next.id == GT.current.id) {
      setState(() {}); // Reduce motion and the like.
      return;
    }
    GT.current = next;
    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle(
        systemNavigationBarColor: next.dark ? Colors.black : next.card,
        systemNavigationBarIconBrightness: next.dark
            ? Brightness.light
            : Brightness.dark,
      ),
    );
    if (!mounted || force) return;
    setState(() {});
    // Every colour reads from the palette, so redraw every screen, keeping where people are.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      void mark(Element e) {
        e.markNeedsBuild();
        e.visitChildren(mark);
      }

      (context as Element).visitChildren(mark);
    });
  }

  /// A tap on the waiting status in the phone's status area or lock screen.
  void _openFromLive(String place) {
    if (place.startsWith('renew/')) {
      RequestScreen.show(kind: 'permission', itemId: place.substring(6));
    } else if (place == 'profile') {
      Nav.goTab(Nav.profile);
    } else if (place == 'overview') {
      Nav.goTab(Nav.overview);
    } else {
      Nav.activityTab.value = 0;
      Nav.goTab(Nav.activity);
    }
  }

  void _onAuth() {
    final id = Auth.instance.signedIn ? Auth.instance.person?.id : null;
    if (id == _personId) return;
    _personId = id;
    Toast.hide();
    if (id != null) {
      Nav.reset();
      Store.instance.start();
      Push.instance.start().then((_) => Push.instance.register());
      LiveStatus.start(_openFromLive);
    } else {
      LiveStatus.stop();
      Store.instance.stop();
      Nav.root.currentState?.popUntil((r) => r.isFirst);
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: Config.appName,
      debugShowCheckedModeBanner: false,
      navigatorKey: Nav.root,
      theme: buildTheme(),
      // Toasts sit above every page, sheet and dialog.
      builder: (context, child) => Overlay(
        key: Toast.overlayKey,
        initialEntries: [OverlayEntry(builder: (_) => child!)],
      ),
      home: _personId == null
          ? const AuthScreen(mode: AuthMode.login)
          : AppShell(
              key: ValueKey(_personId),
              tabs: const [
                OverviewScreen(),
                ProfileScreen(),
                AgentsScreen(),
                ActivityScreen(),
              ],
            ),
    );
  }
}
