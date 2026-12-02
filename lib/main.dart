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
          : (session.isAuthenticated
              ? const MerchantHomeShell()
              : const AuthGatewayScreen()),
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
