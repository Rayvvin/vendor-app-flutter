import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'core/rayvvin_theme.dart';
import 'core/uk_constants.dart';
import 'screens/auth_gateway_screen.dart';
import 'screens/merchant_home_shell.dart';
import 'state/merchant_session.dart';
import 'widgets/studio_widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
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

class RayvvinMerchantApp extends StatelessWidget {
  const RayvvinMerchantApp({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<MerchantSession>();

    return MaterialApp(
      title: 'Rayvvin Merchant UK',
      debugShowCheckedModeBanner: false,
      theme: RayvvinTheme.light(),
      darkTheme: RayvvinTheme.dark(),
      themeMode: session.themeMode,
      home: session.loading
          ? const _RayvvinBootSplash()
          : (session.scopeBlocked
              ? _SuperAdminScopeGuardScreen(
                  email: session.identity?.email ?? '',
                  onSignOut: session.signOut,
                )
              : (session.isAuthenticated
                  ? const MerchantHomeShell()
                  : const AuthGatewayScreen())),
    );
  }
}

class _SuperAdminScopeGuardScreen extends StatelessWidget {
  const _SuperAdminScopeGuardScreen({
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
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.admin_panel_settings_outlined,
                    size: 44,
                    color: RayvvinColors.pine,
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Rayvvin HQ Superadmin Account',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: RayvvinColors.pine,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Signed in as $email (Superadmin HQ scope). The mobile Merchant app is strictly isolated to UK shop owners—please use Rayvvin HQ (admin.rayvvin.com) for superadmin governance.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 13.5,
                      height: 1.45,
                      color: Color(0xFF566B65),
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () => onSignOut(),
                      style: FilledButton.styleFrom(
                        backgroundColor: RayvvinColors.pine,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      child: const Text('Sign Out & Switch to Merchant Account'),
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

class _RayvvinBootSplash extends StatelessWidget {
  const _RayvvinBootSplash();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: RayvvinColors.pine,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RayvvinWordmark(light: true, height: 32),
            SizedBox(height: 10),
            Text(
              'MERCHANT UK · GBP (£)',
              style: TextStyle(
                color: RayvvinColors.mintBright,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.6,
              ),
            ),
            SizedBox(height: 28),
            SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2.4,
                color: RayvvinColors.mintBright,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
