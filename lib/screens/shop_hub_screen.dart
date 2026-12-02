import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/rayvvin_theme.dart';
import '../core/uk_constants.dart';
import '../services/rayvvin_api.dart';
import '../state/merchant_session.dart';
import '../widgets/studio_widgets.dart';
import 'dispatch_hub_screen.dart';
import 'shop_profile_screen.dart';
import 'shoppers_promotions_screens.dart';

class ShopHubScreen extends StatefulWidget {
  const ShopHubScreen({super.key});

  @override
  State<ShopHubScreen> createState() => _ShopHubScreenState();
}

class _ShopHubScreenState extends State<ShopHubScreen> {
  bool _checkingHealth = false;
  Map<String, dynamic>? _health;
  String _currentApiUrl = '';

  @override
  void initState() {
    super.initState();
    _loadApiUrl();
  }

  Future<void> _loadApiUrl() async {
    final url = await RayvvinApi.instance.getMedusaBaseUrl();
    if (mounted) setState(() => _currentApiUrl = url);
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

  Future<void> _runHealthProbe() async {
    setState(() => _checkingHealth = true);
    try {
      final res = await RayvvinApi.instance.checkBackendHealth();
      if (!mounted) return;
      setState(() {
        _health = res;
        _currentApiUrl = res['baseUrl']?.toString() ?? _currentApiUrl;
      });
    } finally {
      if (mounted) setState(() => _checkingHealth = false);
    }
  }

  void _openApiEndpointSheet() {
    final ctrl = TextEditingController(text: _currentApiUrl);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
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
              'Rayvvin Backend API Endpoint',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            const Text(
              'Set your Medusa server URL for OTP, UK Bank verification, and live courier dispatch emails (use http://10.0.2.2:9000 on Android Emulator or your LAN/production URL on a physical phone).',
              style: TextStyle(fontSize: 12.5, color: RayvvinColors.lightMutedInk),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: ctrl,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                labelText: 'Medusa Base URL',
                hintText: 'https://api.rayvvin.com',
                prefixIcon: Icon(Icons.link_rounded, size: 18),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                TextButton(
                  onPressed: () async {
                    await RayvvinApi.instance.setMedusaBaseUrl('');
                    await _loadApiUrl();
                    if (ctx.mounted) Navigator.pop(ctx);
                    _toast('Reset to default endpoint.');
                    _runHealthProbe();
                  },
                  child: const Text('Reset Default'),
                ),
                const Spacer(),
                FilledButton(
                  onPressed: () async {
                    await RayvvinApi.instance.setMedusaBaseUrl(ctrl.text);
                    await _loadApiUrl();
                    if (ctx.mounted) Navigator.pop(ctx);
                    _toast('Backend URL saved.');
                    _runHealthProbe();
                  },
                  child: const Text('Save & Test'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _openChangePasswordSheet() {
    final passCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    bool busy = false;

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
                'Update Merchant Password',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: passCtrl,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'New Password (min 6 chars)',
                  prefixIcon: Icon(Icons.lock_outline, size: 18),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: confirmCtrl,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Confirm New Password',
                  prefixIcon: Icon(Icons.lock_outline, size: 18),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: busy
                    ? null
                    : () async {
                        if (passCtrl.text.length < 6) {
                          _toast('Password must be at least 6 characters.',
                              error: true);
                          return;
                        }
                        if (passCtrl.text != confirmCtrl.text) {
                          _toast('Passwords do not match.', error: true);
                          return;
                        }
                        setSheet(() => busy = true);
                        try {
                          await RayvvinApi.instance.sb.auth.updateUser(
                            UserAttributes(password: passCtrl.text),
                          );
                          if (ctx.mounted) Navigator.pop(ctx);
                          _toast('Password updated cleanly.');
                        } catch (e) {
                          _toast('Could not update password: $e', error: true);
                        } finally {
                          if (ctx.mounted) setSheet(() => busy = false);
                        }
                      },
                child: Text(busy ? 'Updating…' : 'Save New Password'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<MerchantSession>();
    final id = session.identity;
    final shop = id?.shop;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? RayvvinColors.darkMutedInk : RayvvinColors.lightMutedInk;

    final specialtyLabel =
        kUkShopSpecialties[shop?.specialty ?? 'african_groceries'] ??
            'UK African Produce Shop';

    return RefreshIndicator(
      onRefresh: () => session.refreshIdentity(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          // UK Storefront Identity Banner Card
          HairlineCard(
            accentTopColor: RayvvinColors.pine,
            child: Row(
              children: [
                SafeProduceImage(
                  url: shop?.logoUrl,
                  width: 58,
                  height: 58,
                  radius: 12,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              shop?.name ?? 'Your UK Shop',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          StatusBadge(status: session.tradingStatus),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        specialtyLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: muted),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(Icons.location_on_outlined,
                              size: 13.5, color: muted),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              shop?.locationLabel ?? 'United Kingdom',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: isDark
                                    ? RayvvinColors.mintBright
                                    : RayvvinColors.teal,
                              ),
                            ),
                          ),
                          if ((shop?.foodHygieneRating ?? '').isNotEmpty &&
                              shop!.foodHygieneRating != 'na')
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: RayvvinColors.mint,
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Text(
                                'FSA ${shop.foodHygieneRating}',
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: RayvvinColors.pine,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          const SectionHeading(
            title: 'UK Shop Operations',
            subtitle: 'Storefront profile, fulfilment rules, shoppers & promos',
          ),
          const SizedBox(height: 10),

          HairlineCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                _HubTile(
                  icon: Icons.storefront_outlined,
                  title: 'UK Shop Profile & Opening Hours',
                  subtitle: 'Logo, banner, borough postcode, FSA rating & VAT',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const ShopProfileScreen(),
                    ),
                  ),
                ),
                const Divider(height: 1),
                _HubTile(
                  icon: Icons.local_shipping_outlined,
                  title: 'UK Dispatch & Click-and-Collect Hub',
                  subtitle:
                      'Outgoing shipments, cold-chain courier & local van rules',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const DispatchHubScreen(),
                    ),
                  ),
                ),
                const Divider(height: 1),
                _HubTile(
                  icon: Icons.people_outline_rounded,
                  title: 'UK Shoppers Directory',
                  subtitle: 'Repeat diaspora buyers, lifetime £ spend & orders',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const ShoppersDirectoryScreen(),
                    ),
                  ),
                ),
                const Divider(height: 1),
                _HubTile(
                  icon: Icons.local_offer_outlined,
                  title: 'Store Promo Codes (£ / %)',
                  subtitle: 'Create GBP voucher codes for your UK shoppers',
                  badge: session.activePromoCount > 0
                      ? '${session.activePromoCount} live'
                      : null,
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const PromotionsScreen(),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          const SectionHeading(
            title: 'Account & Diagnostics',
            subtitle: 'Appearance, password & live Rayvvin API connection',
          ),
          const SizedBox(height: 10),

          HairlineCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                SwitchListTile(
                  secondary: Icon(
                    isDark
                        ? Icons.dark_mode_outlined
                        : Icons.light_mode_outlined,
                    color: RayvvinColors.teal,
                  ),
                  title: const Text(
                    'Obsidian Pine Dark Theme',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    isDark
                        ? 'Dark surface active'
                        : 'Stoneware Linen light theme active',
                    style: TextStyle(fontSize: 12, color: muted),
                  ),
                  value: isDark,
                  onChanged: (_) => session.toggleTheme(),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.dns_outlined,
                      color: RayvvinColors.teal),
                  title: const Text(
                    'Backend API Endpoint',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    _currentApiUrl.isEmpty
                        ? RayvvinConfig.defaultMedusaBaseUrl
                        : _currentApiUrl,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: muted),
                  ),
                  trailing: TextButton(
                    onPressed: _openApiEndpointSheet,
                    child: const Text('Configure'),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: _health == null
                            ? Text(
                                'Tap "Test Connection" to verify Medusa API & Supabase latency.',
                                style: TextStyle(fontSize: 11.5, color: muted),
                              )
                            : Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  StatusBadge(
                                    status: _health!['apiOk'] == true
                                        ? 'active'
                                        : 'failed',
                                    customLabel: _health!['apiOk'] == true
                                        ? 'Medusa OK · ${_health!['apiMs']}ms'
                                        : 'Medusa Offline',
                                  ),
                                  StatusBadge(
                                    status: _health!['dbOk'] == true
                                        ? 'active'
                                        : 'failed',
                                    customLabel: _health!['dbOk'] == true
                                        ? 'DB OK · ${_health!['dbMs']}ms'
                                        : 'DB Error',
                                  ),
                                ],
                              ),
                      ),
                      OutlinedButton(
                        onPressed: _checkingHealth ? null : _runHealthProbe,
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 34),
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                        ),
                        child: Text(
                          _checkingHealth ? 'Testing…' : 'Test Connection',
                          style: const TextStyle(fontSize: 11.5),
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.lock_reset_outlined,
                      color: RayvvinColors.teal),
                  title: const Text(
                    'Change Password',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    id?.email ?? '',
                    style: TextStyle(fontSize: 12, color: muted),
                  ),
                  trailing: Icon(Icons.chevron_right_rounded, color: muted),
                  onTap: _openChangePasswordSheet,
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          OutlinedButton.icon(
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Sign Out of Rayvvin Merchant?'),
                  content: const Text(
                    'You can sign back in anytime to manage your UK shop.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Stay Signed In'),
                    ),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: RayvvinColors.danger,
                      ),
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Sign Out'),
                    ),
                  ],
                ),
              );
              if (ok == true && context.mounted) {
                await context.read<MerchantSession>().signOut();
              }
            },
            style: OutlinedButton.styleFrom(
              foregroundColor: RayvvinColors.danger,
              side: BorderSide(
                color: RayvvinColors.danger.withValues(alpha: 0.45),
              ),
            ),
            icon: const Icon(Icons.logout_rounded, size: 18),
            label: const Text('Sign Out'),
          ),
        ],
      ),
    );
  }
}

class _HubTile extends StatelessWidget {
  const _HubTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.badge,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? RayvvinColors.darkMutedInk : RayvvinColors.lightMutedInk;
    return ListTile(
      onTap: onTap,
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: isDark ? RayvvinColors.darkSubtle : RayvvinColors.mint,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(
          icon,
          size: 20,
          color: isDark ? RayvvinColors.mintBright : RayvvinColors.pine,
        ),
      ),
      title: Text(
        title,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        subtitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 12, color: muted),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (badge != null) ...[
            StatusBadge(status: 'active', customLabel: badge),
            const SizedBox(width: 6),
          ],
          Icon(Icons.chevron_right_rounded, color: muted),
        ],
      ),
    );
  }
}
