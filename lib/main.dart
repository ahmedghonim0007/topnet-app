import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:hasatelnet/screens/login.dart';
import 'package:hasatelnet/screens/pending.dart';
import 'package:hasatelnet/screens/register.dart';
import 'package:hasatelnet/screens/settings.dart';
import 'package:hasatelnet/screens/splash.dart';
import 'package:hasatelnet/screens/shell.dart';
import 'package:hasatelnet/store.dart';
import 'package:hasatelnet/theme.dart';

const bool kDemoBuild = bool.fromEnvironment('DEMO');

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final state = AppState();
  String? demoScreen;
  double? splashAt;
  if (kDemoBuild) {
    seedDemo(state);
    demoScreen = Uri.base.queryParameters['screen'];
    splashAt = double.tryParse(Uri.base.queryParameters['p'] ?? '');
    if (demoScreen == 'login') {
      state.sessionAccountId = null;
    }
  } else {
    state.load();
  }
  runApp(HasatElNetApp(state: state, demoScreen: demoScreen, splashAt: splashAt));
}

class HasatElNetApp extends StatelessWidget {
  final AppState state;
  final String? demoScreen;
  final double? splashAt;
  const HasatElNetApp({super.key, required this.state, this.demoScreen, this.splashAt});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'توب نت',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      locale: const Locale('ar', 'EG'),
      supportedLocales: const [Locale('ar', 'EG'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child ?? const SizedBox.shrink(),
      ),
      home: AppGate(state: state, demoScreen: demoScreen, splashAt: splashAt),
    );
  }
}

/// شاشة الافتتاح الأول، وبعدها باقي التطبيق.
class AppGate extends StatefulWidget {
  final AppState state;
  final String? demoScreen;
  final double? splashAt;
  const AppGate({super.key, required this.state, required this.demoScreen, this.splashAt});

  @override
  State<AppGate> createState() => _AppGateState();
}

class _AppGateState extends State<AppGate> {
  late bool _splashDone;

  @override
  void initState() {
    super.initState();
    // نسخة العرض (الديمو) بتتخطى الافتتاح إلا لو مطلوب تصويره.
    _splashDone = kDemoBuild && widget.demoScreen != 'splash';
  }

  @override
  Widget build(BuildContext context) {
    if (!_splashDone) {
      return SplashScreen(
        startAt: widget.splashAt,
        onDone: () => setState(() => _splashDone = true),
      );
    }
    return RootRouter(state: widget.state, demoScreen: widget.demoScreen);
  }
}

class RootRouter extends StatelessWidget {
  final AppState state;
  final String? demoScreen;
  const RootRouter({super.key, required this.state, this.demoScreen});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: state,
      builder: (context, _) {
        if (!state.loaded) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator(color: AppColors.cyan)),
          );
        }
        final me = state.me;
        if (demoScreen == 'register') return RegisterScreen(state: state);
        if (me == null) return LoginScreen(state: state);
        if (demoScreen == 'settings') {
          return SettingsScreen(state: state, hostRunning: true);
        }
        if (!me.isActive) return PendingScreen(state: state);
        return ShellScreen(state: state, initialTab: demoTabIndex(demoScreen));
      },
    );
  }
}

int demoTabIndex(String? screen) {
  switch (screen) {
    case 'usage':
      return 1;
    case 'devices':
      return 2;
    case 'members':
      return 3;
    default:
      return 0;
  }
}
