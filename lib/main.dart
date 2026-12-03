import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'core/rayvvin_theme.dart';
import 'core/uk_constants.dart';
import 'screens/auth_gateway_screen.dart';
import 'screens/merchant_home_shell.dart';
import 'screens/splash_screen.dart';
import 'state/merchant_session.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize en_GB date/currency symbols BEFORE any widget renders so
  // DateFormat(..., 'en_GB') never throws LocaleDataException on Web/Mobile.
  await initializeDateFormatting('en_GB', null);

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ),
  );

  await Supabase.initialize(
    url: RayvvinConfig.supabaseUrl,
    publishableKey: RayvvinConfig.supabaseAnonKey,
  );

  runApp(
    ChangeNotifierProvider(
      create: (_) => MerchantSession(),
      child: const RayvvinMerchantApp(),
    ),
  );
}

class RayvvinMerchantApp extends StatefulWidget {
  const RayvvinMerchantApp({super.key});

  @override
  State<RayvvinMerchantApp> createState() => _RayvvinMerchantAppState();
}

class _RayvvinMerchantAppState extends State<RayvvinMerchantApp> {
  bool _splashMinElapsed = false;
  Timer? _splashTimer;

  @override
  void initState() {
    super.initState();
    _splashTimer = Timer(const Duration(milliseconds: 1450), () {
      if (mounted) setState(() => _splashMinElapsed = true);
    });
  }

  @override
  void dispose() {
    _splashTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<MerchantSession>();
    final showSplash = session.loading || !_splashMinElapsed;

    Widget target;
    if (showSplash) {
      target = const RayvvinSplashScreen(key: ValueKey('splash'));
    } else if (session.scopeBlocked) {
      target = _SuperAdminScopeGuardScreen(
        key: const ValueKey('scope-guard'),
        email: session.identity?.email ?? '',
        onSignOut: session.signOut,
      );
    } else if (session.isAuthenticated) {
      target = const MerchantHomeShell(key: ValueKey('merchant-shell'));
    } else {
      target = const AuthGatewayScreen(key: ValueKey('auth-gateway'));
    }

    return MaterialApp(
      title: 'Rayvvin Merchant UK',
      debugShowCheckedModeBanner: false,
      theme: RayvvinTheme.light(),
      darkTheme: RayvvinTheme.dark(),
      themeMode: session.themeMode,
      home: AnimatedSwitcher(
        duration: const Duration(milliseconds: 420),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        child: target,
      ),
    );
  }
}

class _SuperAdminScopeGuardScreen extends StatelessWidget {
  const _SuperAdminScopeGuardScreen({
    super.key,
    required this.email,
    required this.onSignOut,
  });

  final String email;
  final Future<void> Function() onSignOut;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: RayvvinColors.pine,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Container(
              constraints: const BoxConstraints(maxWidth: 420),
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: RayvvinColors.lightSurface,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.24),
                    blurRadius: 32,
                    offset: const Offset(0, 14),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      color: RayvvinColors.mint,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: const Icon(
                      Icons.shield_outlined,
                      size: 30,
                      color: RayvvinColors.pine,
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'Rayvvin HQ Account Detected',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: RayvvinColors.pine,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Signed in as $email (HQ Superadmin). The mobile Merchant app is strictly for UK shop owners — use Rayvvin HQ at admin.rayvvin.com for platform governance.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 13.5,
                      height: 1.5,
                      color: RayvvinColors.lightMutedInk,
                    ),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () => onSignOut(),
                      style: FilledButton.styleFrom(
                        backgroundColor: RayvvinColors.pine,
                        minimumSize: const Size(0, 50),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text('Switch to UK Merchant Account'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
