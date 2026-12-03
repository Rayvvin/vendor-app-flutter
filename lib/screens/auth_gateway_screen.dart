import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/rayvvin_theme.dart';
import '../core/uk_constants.dart';
import '../services/rayvvin_api.dart';
import '../state/merchant_session.dart';
import '../widgets/studio_widgets.dart';

class AuthGatewayScreen extends StatefulWidget {
  const AuthGatewayScreen({super.key});

  @override
  State<AuthGatewayScreen> createState() => _AuthGatewayScreenState();
}

class _AuthGatewayScreenState extends State<AuthGatewayScreen> {
  // Show a crisp editorial mobile welcome screen first, then slide into Sign In / Open a UK Shop.
  bool _showWelcome = true;
  int _welcomePage = 0;
  final _pageCtrl = PageController();

  bool _isSignup = false;
  int _signupStep = 1;
  bool _busy = false;
  bool _obscurePassword = true;

  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _firstNameCtrl = TextEditingController();
  final _lastNameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController(text: '+44 ');
  final _shopNameCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _postcodeCtrl = TextEditingController();

  String _specialty = 'african_groceries';
  String _city = kUkDiasporaCities.first;
  String _hygieneRating = '5';
  final Set<String> _deliveryModes = {'uk_courier', 'click_collect'};

  static const _slides = [
    (
      image: 'assets/images/editorial_uk_grocer.jpg',
      eyebrow: 'RAYVVIN MERCHANT UK',
      title: 'Run your UK African produce shop from your pocket.',
      body:
          'List yams, plantains, swallow flours, and fresh greens priced in £ GBP — synced live to Rayvvin shoppers across Britain.',
    ),
    (
      image: 'assets/images/editorial_coldchain_fresh.jpg',
      eyebrow: 'UK DISPATCH & COLLECT',
      title: 'Pack Royal Mail, DPD Chilled & Click-and-Collect fast.',
      body:
          'Manage incoming orders, send live tracking links, and tag chilled or frozen cold-chain parcels in seconds.',
    ),
    (
      image: 'assets/images/hero_produce_spread.jpg',
      eyebrow: 'FASTER PAYMENTS (£)',
      title: 'Settle earnings directly to your UK business bank.',
      body:
          'Track card, PayHelp, and crypto baskets in real time and withdraw £ GBP via UK Faster Payments whenever you choose.',
    ),
  ];

  @override
  void dispose() {
    _pageCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _firstNameCtrl.dispose();
    _lastNameCtrl.dispose();
    _phoneCtrl.dispose();
    _shopNameCtrl.dispose();
    _addressCtrl.dispose();
    _postcodeCtrl.dispose();
    super.dispose();
  }

  void _toast(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: error ? RayvvinColors.danger : RayvvinColors.pine,
      ),
    );
  }

  void _enterAuth({required bool signup}) {
    setState(() {
      _showWelcome = false;
      _isSignup = signup;
      _signupStep = 1;
    });
  }

  Future<void> _handleSignIn() async {
    final email = _emailCtrl.text.trim();
    final pass = _passCtrl.text;
    if (email.isEmpty || pass.isEmpty) {
      _toast('Enter your merchant email and password.', error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      await RayvvinApi.instance.signIn(email, pass);
      if (!mounted) return;
      await context.read<MerchantSession>().refreshIdentity();
    } catch (e) {
      _toast(e.toString().replaceFirst('Exception: ', ''), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _handleNextStep() async {
    final email = _emailCtrl.text.trim();
    final pass = _passCtrl.text;
    if (_firstNameCtrl.text.trim().isEmpty || email.isEmpty || pass.length < 6) {
      _toast(
        'Enter your name, business email, and a password of at least 6 characters.',
        error: true,
      );
      return;
    }
    setState(() => _busy = true);
    try {
      final ok = await RayvvinApi.instance.checkEmailAvailable(email);
      if (!ok) {
        _toast('This email is already registered. Switch to Sign In.', error: true);
        return;
      }
      setState(() => _signupStep = 2);
    } catch (e) {
      _toast(e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _handleCompleteSignup() async {
    if (_shopNameCtrl.text.trim().isEmpty) {
      _toast('Enter your UK shop name.', error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      final msg = await RayvvinApi.instance.registerUkShop(
        email: _emailCtrl.text.trim(),
        password: _passCtrl.text,
        firstName: _firstNameCtrl.text.trim(),
        lastName: _lastNameCtrl.text.trim(),
        phone: _phoneCtrl.text.trim(),
        shopName: _shopNameCtrl.text.trim(),
        specialty: _specialty,
        address: _addressCtrl.text.trim(),
        city: _city,
        postcode: _postcodeCtrl.text.trim(),
        foodHygieneRating: _hygieneRating,
        deliveryModes: _deliveryModes.toList(),
      );
      _toast(msg);
      if (!mounted) return;
      await context.read<MerchantSession>().refreshIdentity();
    } catch (e) {
      _toast(e.toString().replaceFirst('Exception: ', ''), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _openForgotPasswordSheet() {
    final resetEmailCtrl = TextEditingController(text: _emailCtrl.text.trim());
    final otpCtrl = TextEditingController();
    final newPassCtrl = TextEditingController();
    bool codeSent = false;
    bool sheetBusy = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            6,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Reset Merchant Password',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              Text(
                codeSent
                    ? 'Enter the 6-digit code sent to ${resetEmailCtrl.text.trim()} and choose a new password.'
                    : 'We will email a 6-digit security code to reset your Rayvvin login.',
                style: const TextStyle(
                  fontSize: 13,
                  color: RayvvinColors.lightMutedInk,
                ),
              ),
              const SizedBox(height: 16),
              if (!codeSent) ...[
                TextField(
                  controller: resetEmailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Registered Email',
                    prefixIcon: Icon(Icons.mail_outline_rounded, size: 19),
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: sheetBusy
                      ? null
                      : () async {
                          final em = resetEmailCtrl.text.trim().toLowerCase();
                          if (em.isEmpty) return;
                          setSheet(() => sheetBusy = true);
                          final res = await RayvvinApi.instance.medusaRequest(
                            '/admin/users/password-reset-otp/request',
                            method: 'POST',
                            body: {'email': em},
                          );
                          setSheet(() => sheetBusy = false);
                          if (res.ok) {
                            setSheet(() => codeSent = true);
                            _toast('6-digit reset code sent to $em');
                          } else {
                            _toast(
                              res.error ?? 'Could not send reset code',
                              error: true,
                            );
                          }
                        },
                  child: Text(sheetBusy ? 'Sending…' : 'Send 6-Digit Reset Code'),
                ),
              ] else ...[
                TextField(
                  controller: otpCtrl,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  decoration: const InputDecoration(
                    labelText: '6-Digit Verification Code',
                    prefixIcon: Icon(Icons.pin_outlined, size: 19),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: newPassCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'New Password (min 6 chars)',
                    prefixIcon: Icon(Icons.lock_outline_rounded, size: 19),
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: sheetBusy
                      ? null
                      : () async {
                          setSheet(() => sheetBusy = true);
                          final res = await RayvvinApi.instance.medusaRequest(
                            '/admin/users/password-reset-otp/confirm',
                            method: 'POST',
                            body: {
                              'email': resetEmailCtrl.text.trim().toLowerCase(),
                              'code': otpCtrl.text.trim(),
                              'password': newPassCtrl.text,
                            },
                          );
                          setSheet(() => sheetBusy = false);
                          if (res.ok) {
                            if (ctx.mounted) Navigator.pop(ctx);
                            _toast('Password updated! You can sign in now.');
                          } else {
                            _toast(res.error ?? 'Invalid code', error: true);
                          }
                        },
                  child: Text(sheetBusy ? 'Updating…' : 'Confirm New Password'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 340),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      child: _showWelcome
          ? _buildWelcomeExperience()
          : _buildAuthFormScreen(),
    );
  }

  Widget _buildWelcomeExperience() {
    final slide = _slides[_welcomePage];

    return Scaffold(
      key: const ValueKey('welcome-carousel'),
      backgroundColor: RayvvinColors.pine,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Full-bleed swipeable editorial UK African grocer photography
          PageView.builder(
            controller: _pageCtrl,
            itemCount: _slides.length,
            onPageChanged: (i) => setState(() => _welcomePage = i),
            itemBuilder: (_, idx) => Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(
                  _slides[idx].image,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) =>
                      Container(color: RayvvinColors.pine),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        RayvvinColors.pine.withValues(alpha: 0.65),
                        RayvvinColors.pine.withValues(alpha: 0.25),
                        RayvvinColors.pine.withValues(alpha: 0.88),
                        const Color(0xFF061E1A),
                      ],
                      stops: const [0.0, 0.34, 0.68, 1.0],
                    ),
                  ),
                ),
              ],
            ),
          ),

          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 14, 22, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Top wordmark + Skip to Sign In
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const RayvvinWordmark(light: true, height: 24),
                      TextButton(
                        onPressed: () => _enterAuth(signup: false),
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.white,
                          backgroundColor: Colors.white.withValues(alpha: 0.14),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                        child: const Text(
                          'Sign In',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const Spacer(),

                  // Animated copy block
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 260),
                    child: Column(
                      key: ValueKey(_welcomePage),
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: RayvvinColors.terracotta.withValues(alpha: 0.92),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            slide.eyebrow,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.2,
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          slide.title,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            height: 1.14,
                            letterSpacing: -0.6,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          slide.body,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.84),
                            fontSize: 14,
                            height: 1.48,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 22),

                  // Interactive page indicator pills
                  Row(
                    children: List.generate(_slides.length, (i) {
                      final active = i == _welcomePage;
                      return GestureDetector(
                        onTap: () => _pageCtrl.animateToPage(
                          i,
                          duration: const Duration(milliseconds: 280),
                          curve: Curves.easeOutCubic,
                        ),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          margin: const EdgeInsets.only(right: 7),
                          width: active ? 28 : 8,
                          height: 7,
                          decoration: BoxDecoration(
                            color: active
                                ? RayvvinColors.mintBright
                                : Colors.white.withValues(alpha: 0.34),
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      );
                    }),
                  ),

                  const SizedBox(height: 24),

                  // Primary & Secondary Native CTAs
                  FilledButton(
                    onPressed: () => _enterAuth(signup: false),
                    style: FilledButton.styleFrom(
                      backgroundColor: RayvvinColors.lightCanvas,
                      foregroundColor: RayvvinColors.pine,
                      minimumSize: const Size(double.infinity, 54),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: const Text(
                      'Sign In to Your Shop',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(height: 11),
                  OutlinedButton(
                    onPressed: () => _enterAuth(signup: true),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: BorderSide(
                        color: Colors.white.withValues(alpha: 0.38),
                        width: 1.2,
                      ),
                      minimumSize: const Size(double.infinity, 52),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: const Text(
                      'Open a New UK Shop',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAuthFormScreen() {
    final session = context.watch<MerchantSession>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canvas = isDark ? RayvvinColors.darkCanvas : RayvvinColors.lightCanvas;

    return Scaffold(
      key: const ValueKey('auth-form'),
      backgroundColor: canvas,
      body: CustomScrollView(
        slivers: [
          // Compact editorial photographic header with smooth rounded sheet overlap
          SliverToBoxAdapter(
            child: SizedBox(
              height: 204 + MediaQuery.of(context).padding.top,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(
                    'assets/images/editorial_uk_grocer.jpg',
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) =>
                        Container(color: RayvvinColors.pine),
                  ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          RayvvinColors.pine.withValues(alpha: 0.78),
                          RayvvinColors.pine.withValues(alpha: 0.92),
                        ],
                      ),
                    ),
                  ),
                  SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 36),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              IconButton(
                                tooltip: 'Back to overview',
                                onPressed: () =>
                                    setState(() => _showWelcome = true),
                                style: IconButton.styleFrom(
                                  backgroundColor:
                                      Colors.white.withValues(alpha: 0.14),
                                  foregroundColor: Colors.white,
                                ),
                                icon: const Icon(
                                  Icons.arrow_back_rounded,
                                  size: 19,
                                ),
                              ),
                              const SizedBox(width: 10),
                              const RayvvinWordmark(light: true, height: 22),
                              const Spacer(),
                              IconButton(
                                onPressed: session.toggleTheme,
                                style: IconButton.styleFrom(
                                  backgroundColor:
                                      Colors.white.withValues(alpha: 0.14),
                                  foregroundColor: Colors.white,
                                ),
                                icon: Icon(
                                  isDark
                                      ? Icons.light_mode_outlined
                                      : Icons.dark_mode_outlined,
                                  size: 19,
                                ),
                              ),
                            ],
                          ),
                          const Spacer(),
                          Text(
                            _isSignup
                                ? 'Open your UK shop'
                                : 'Welcome back, Merchant',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 25,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.5,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _isSignup
                                ? 'Launch your African produce storefront in £ GBP.'
                                : 'Manage live orders, catalogue & UK payouts.',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.78),
                              fontSize: 13.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: Container(
                      height: 24,
                      decoration: BoxDecoration(
                        color: canvas,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(28),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Main Warm-Linen Native Form Sheet
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 2, 20, 36),
            sliver: SliverToBoxAdapter(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Pill Mode Switcher
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: isDark
                              ? RayvvinColors.darkSurface
                              : RayvvinColors.lightSubtle,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: _ModeTab(
                                label: 'Sign In',
                                selected: !_isSignup,
                                onTap: () => setState(() {
                                  _isSignup = false;
                                  _signupStep = 1;
                                }),
                              ),
                            ),
                            Expanded(
                              child: _ModeTab(
                                label: 'Open a UK Shop',
                                selected: _isSignup,
                                onTap: () => setState(() {
                                  _isSignup = true;
                                  _signupStep = 1;
                                }),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 22),

                      if (!_isSignup)
                        _buildSignInForm()
                      else if (_signupStep == 1)
                        _buildSignupStep1()
                      else
                        _buildSignupStep2(),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSignInForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _emailCtrl,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(
            labelText: 'Merchant Email',
            hintText: 'you@yourukshop.co.uk',
            prefixIcon: Icon(Icons.mail_outline_rounded, size: 19),
          ),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _passCtrl,
          obscureText: _obscurePassword,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) {
            if (!_busy) _handleSignIn();
          },
          decoration: InputDecoration(
            labelText: 'Password',
            prefixIcon: const Icon(Icons.lock_outline_rounded, size: 19),
            suffixIcon: IconButton(
              icon: Icon(
                _obscurePassword
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
                size: 19,
              ),
              onPressed: () =>
                  setState(() => _obscurePassword = !_obscurePassword),
            ),
          ),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: _openForgotPasswordSheet,
            child: const Text(
              'Forgot password?',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
          ),
        ),
        const SizedBox(height: 6),
        FilledButton(
          onPressed: _busy ? null : _handleSignIn,
          style: FilledButton.styleFrom(
            minimumSize: const Size(double.infinity, 54),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          child: _busy
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: Colors.white,
                  ),
                )
              : const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('Enter Merchant Studio'),
                    SizedBox(width: 8),
                    Icon(Icons.arrow_forward_rounded, size: 19),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _buildSignupStep1() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'STEP 1 OF 2 · OWNER ACCOUNT',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.2,
            color: RayvvinColors.terracotta,
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _firstNameCtrl,
                decoration: const InputDecoration(labelText: 'First Name *'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _lastNameCtrl,
                decoration: const InputDecoration(labelText: 'Last Name'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _emailCtrl,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(
            labelText: 'Business Email *',
            hintText: 'orders@yourshop.co.uk',
            prefixIcon: Icon(Icons.mail_outline_rounded, size: 19),
          ),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _phoneCtrl,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(
            labelText: 'UK Mobile / Shop Phone',
            hintText: '+44 7700 900123',
            prefixIcon: Icon(Icons.phone_outlined, size: 19),
          ),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _passCtrl,
          obscureText: _obscurePassword,
          decoration: InputDecoration(
            labelText: 'Password (min 6 chars) *',
            prefixIcon: const Icon(Icons.lock_outline_rounded, size: 19),
            suffixIcon: IconButton(
              icon: Icon(
                _obscurePassword
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
                size: 19,
              ),
              onPressed: () =>
                  setState(() => _obscurePassword = !_obscurePassword),
            ),
          ),
        ),
        const SizedBox(height: 22),
        FilledButton(
          onPressed: _busy ? null : _handleNextStep,
          style: FilledButton.styleFrom(
            minimumSize: const Size(double.infinity, 54),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          child: _busy
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: Colors.white,
                  ),
                )
              : const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('Continue to UK Shop Details'),
                    SizedBox(width: 8),
                    Icon(Icons.arrow_forward_rounded, size: 19),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _buildSignupStep2() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'STEP 2 OF 2 · UK STOREFRONT',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.2,
                color: RayvvinColors.terracotta,
              ),
            ),
            TextButton.icon(
              onPressed: () => setState(() => _signupStep = 1),
              icon: const Icon(Icons.arrow_back_rounded, size: 15),
              label: const Text('Back', style: TextStyle(fontSize: 12.5)),
            ),
          ],
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _shopNameCtrl,
          decoration: const InputDecoration(
            labelText: 'UK Shop / Business Name *',
            hintText: 'e.g. Peckham Naija Foods',
            prefixIcon: Icon(Icons.storefront_outlined, size: 19),
          ),
        ),
        const SizedBox(height: 14),
        DropdownButtonFormField<String>(
          initialValue: _specialty,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Primary Specialty'),
          items: kUkShopSpecialties.entries
              .map(
                (e) => DropdownMenuItem(
                  value: e.key,
                  child: Text(e.value, overflow: TextOverflow.ellipsis),
                ),
              )
              .toList(),
          onChanged: (v) => setState(() => _specialty = v ?? _specialty),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _addressCtrl,
          decoration: const InputDecoration(
            labelText: 'UK Street Address',
            hintText: 'e.g. 42 Rye Lane, Peckham',
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              flex: 3,
              child: DropdownButtonFormField<String>(
                initialValue: _city,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'UK City / Borough'),
                items: kUkDiasporaCities
                    .map(
                      (c) => DropdownMenuItem(
                        value: c,
                        child: Text(c, overflow: TextOverflow.ellipsis),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setState(() => _city = v ?? _city),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: TextField(
                controller: _postcodeCtrl,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(
                  labelText: 'Postcode',
                  hintText: 'SE15 5BS',
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        DropdownButtonFormField<String>(
          initialValue: _hygieneRating,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'FSA Food Hygiene Rating'),
          items: const [
            DropdownMenuItem(value: '5', child: Text('5 — Very Good')),
            DropdownMenuItem(value: '4', child: Text('4 — Good')),
            DropdownMenuItem(value: '3', child: Text('3 — Satisfactory')),
            DropdownMenuItem(value: 'awaiting', child: Text('Awaiting Inspection')),
            DropdownMenuItem(value: 'na', child: Text('Not Applicable')),
          ],
          onChanged: (v) => setState(() => _hygieneRating = v ?? '5'),
        ),
        const SizedBox(height: 16),
        const Text(
          'UK Fulfilment Options',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: kUkDeliveryModes.entries.map((entry) {
            final selected = _deliveryModes.contains(entry.key);
            return FilterChip(
              label: Text(entry.value['label']!, style: const TextStyle(fontSize: 12)),
              selected: selected,
              onSelected: (val) => setState(() {
                if (val) {
                  _deliveryModes.add(entry.key);
                } else {
                  _deliveryModes.remove(entry.key);
                }
              }),
            );
          }).toList(),
        ),
        const SizedBox(height: 22),
        FilledButton(
          onPressed: _busy ? null : _handleCompleteSignup,
          style: FilledButton.styleFrom(
            backgroundColor: RayvvinColors.terracotta,
            minimumSize: const Size(double.infinity, 54),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          child: _busy
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: Colors.white,
                  ),
                )
              : const Text('Launch UK Shop & GBP Wallet'),
        ),
      ],
    );
  }
}

class _ModeTab extends StatelessWidget {
  const _ModeTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(11),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(
          color: selected
              ? (isDark ? RayvvinColors.teal : RayvvinColors.pine)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: selected
                ? Colors.white
                : (isDark
                    ? RayvvinColors.darkMutedInk
                    : RayvvinColors.lightMutedInk),
          ),
        ),
      ),
    );
  }
}
