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

  @override
  void dispose() {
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
      _toast('Enter your name, email, and a password of at least 6 characters.',
          error: true);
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
            8,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Reset Merchant Password',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                codeSent
                    ? 'Enter the 6-digit code sent to ${resetEmailCtrl.text.trim()} and choose a new password.'
                    : 'We will email a 6-digit security code to reset your Rayvvin login.',
                style: const TextStyle(fontSize: 13, color: RayvvinColors.lightMutedInk),
              ),
              const SizedBox(height: 16),
              if (!codeSent) ...[
                TextField(
                  controller: resetEmailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Registered Email',
                    prefixIcon: Icon(Icons.mail_outline, size: 18),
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
                            _toast(res.error ?? 'Could not send reset code', error: true);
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
                    prefixIcon: Icon(Icons.pin_outlined, size: 18),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: newPassCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'New Password (min 6 chars)',
                    prefixIcon: Icon(Icons.lock_outline, size: 18),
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
    final session = context.watch<MerchantSession>();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          // Deep Obsidian Pine Editorial Header Banner
          SliverToBoxAdapter(
            child: Container(
              color: RayvvinColors.pine,
              padding: EdgeInsets.fromLTRB(
                20,
                MediaQuery.of(context).padding.top + 18,
                20,
                28,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Row(
                        children: [
                          RayvvinWordmark(light: true, height: 24),
                          SizedBox(width: 10),
                          Text(
                            'MERCHANT UK',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.5,
                              color: RayvvinColors.mintBright,
                            ),
                          ),
                        ],
                      ),
                      IconButton(
                        onPressed: session.toggleTheme,
                        icon: Icon(
                          isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                          color: Colors.white70,
                          size: 20,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  const Text(
                    'Run your UK African produce shop in GBP (£).',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 25,
                      fontWeight: FontWeight.w800,
                      height: 1.15,
                      letterSpacing: -0.4,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Pack Royal Mail, DPD Chilled & Click-and-Collect orders and settle straight to your UK bank.',
                    style: TextStyle(
                      color: Color(0xFFB7CFC7),
                      fontSize: 13.5,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: const [
                      _HeaderTag(label: 'GBP (£) Settlements'),
                      _HeaderTag(label: 'Chilled & Frozen Tags'),
                      _HeaderTag(label: 'UK Couriers & Collect'),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // Main Auth / Onboarding Card
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 36),
            sliver: SliverToBoxAdapter(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Mode Segmented Switcher
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: isDark
                              ? RayvvinColors.darkSurface
                              : RayvvinColors.lightSurface,
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(
                            color: isDark
                                ? RayvvinColors.darkLine
                                : RayvvinColors.lightLine,
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: _ModeTab(
                                label: 'Merchant Sign In',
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
                      const SizedBox(height: 16),

                      HairlineCard(
                        padding: const EdgeInsets.all(20),
                        child: !_isSignup
                            ? _buildSignInForm()
                            : (_signupStep == 1
                                ? _buildSignupStep1()
                                : _buildSignupStep2()),
                      ),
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
        const Text(
          'Sign in to your shop',
          style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        const Text(
          'Access your live GBP sales, produce inventory, and UK dispatch desk.',
          style: TextStyle(fontSize: 12.5, color: RayvvinColors.lightMutedInk),
        ),
        const SizedBox(height: 18),
        TextField(
          controller: _emailCtrl,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(
            labelText: 'Merchant Email',
            hintText: 'you@yourukshop.co.uk',
            prefixIcon: Icon(Icons.mail_outline, size: 18),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _passCtrl,
          obscureText: _obscurePassword,
          decoration: InputDecoration(
            labelText: 'Password',
            prefixIcon: const Icon(Icons.lock_outline, size: 18),
            suffixIcon: IconButton(
              icon: Icon(
                _obscurePassword
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
                size: 18,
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
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
            ),
          ),
        ),
        const SizedBox(height: 4),
        FilledButton.icon(
          onPressed: _busy ? null : _handleSignIn,
          icon: _busy
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                )
              : const Icon(Icons.arrow_forward_rounded, size: 18),
          label: Text(_busy ? 'Signing in…' : 'Enter Merchant Studio'),
        ),
      ],
    );
  }

  Widget _buildSignupStep1() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'STEP 1 OF 2 · OWNER LOGIN',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.2,
            color: RayvvinColors.teal,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Create your merchant account',
          style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _firstNameCtrl,
                decoration: const InputDecoration(labelText: 'First Name *'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _lastNameCtrl,
                decoration: const InputDecoration(labelText: 'Last Name'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _emailCtrl,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(
            labelText: 'Business Email *',
            hintText: 'orders@yourshop.co.uk',
            prefixIcon: Icon(Icons.mail_outline, size: 18),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _phoneCtrl,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(
            labelText: 'UK Phone Number',
            hintText: '+44 7700 900123',
            prefixIcon: Icon(Icons.phone_outlined, size: 18),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _passCtrl,
          obscureText: _obscurePassword,
          decoration: InputDecoration(
            labelText: 'Password (min 6 chars) *',
            prefixIcon: const Icon(Icons.lock_outline, size: 18),
            suffixIcon: IconButton(
              icon: Icon(
                _obscurePassword
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
                size: 18,
              ),
              onPressed: () =>
                  setState(() => _obscurePassword = !_obscurePassword),
            ),
          ),
        ),
        const SizedBox(height: 18),
        FilledButton.icon(
          onPressed: _busy ? null : _handleNextStep,
          icon: _busy
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                )
              : const Icon(Icons.arrow_forward_rounded, size: 18),
          label: const Text('Continue to UK Shop Details'),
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
              'STEP 2 OF 2 · UK SHOP',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
                color: RayvvinColors.teal,
              ),
            ),
            TextButton.icon(
              onPressed: () => setState(() => _signupStep = 1),
              icon: const Icon(Icons.arrow_back, size: 15),
              label: const Text('Back', style: TextStyle(fontSize: 12)),
            ),
          ],
        ),
        const Text(
          'Set up your UK storefront',
          style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _shopNameCtrl,
          decoration: const InputDecoration(
            labelText: 'UK Shop / Business Name *',
            hintText: 'e.g. Peckham Naija Foods',
            prefixIcon: Icon(Icons.storefront_outlined, size: 18),
          ),
        ),
        const SizedBox(height: 12),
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
        const SizedBox(height: 12),
        TextField(
          controller: _addressCtrl,
          decoration: const InputDecoration(
            labelText: 'UK Street Address',
            hintText: 'e.g. 42 Rye Lane, Peckham',
          ),
        ),
        const SizedBox(height: 12),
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
        const SizedBox(height: 12),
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
        const SizedBox(height: 14),
        const Text(
          'UK Fulfilment Options',
          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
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
        const SizedBox(height: 18),
        FilledButton.icon(
          onPressed: _busy ? null : _handleCompleteSignup,
          icon: _busy
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                )
              : const Icon(Icons.verified_outlined, size: 18),
          label: Text(_busy ? 'Provisioning Shop…' : 'Launch UK Shop & GBP Wallet'),
        ),
      ],
    );
  }
}

class _HeaderTag extends StatelessWidget {
  const _HeaderTag({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: RayvvinColors.mintBright,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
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
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: selected ? RayvvinColors.pine : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : RayvvinColors.lightMutedInk,
          ),
        ),
      ),
    );
  }
}
