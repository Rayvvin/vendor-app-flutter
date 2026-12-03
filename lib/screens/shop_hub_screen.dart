import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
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
  void _toast(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: error ? RayvvinColors.danger : RayvvinColors.pine,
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
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: passCtrl,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'New Password (min 6 chars)',
                  prefixIcon: Icon(Icons.lock_outline_rounded, size: 19),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: confirmCtrl,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Confirm New Password',
                  prefixIcon: Icon(Icons.lock_outline_rounded, size: 19),
                ),
              ),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: busy
                    ? null
                    : () async {
                        if (passCtrl.text.length < 6) {
                          _toast(
                            'Password must be at least 6 characters.',
                            error: true,
                          );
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
                          _toast('Password updated.');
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

  void _openMerchantHelpSheet() {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Rayvvin UK Merchant Support',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            const Text(
              'Need help with UK courier dispatch, chilled packaging, GBP Faster Payments payouts, or FSA shop verification?',
              style: TextStyle(
                fontSize: 13.5,
                height: 1.45,
                color: RayvvinColors.lightMutedInk,
              ),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: () async {
                final uri = Uri.parse(
                  'mailto:${RayvvinConfig.supportEmail}?subject=Rayvvin%20UK%20Merchant%20Support',
                );
                await launchUrl(uri, mode: LaunchMode.externalApplication);
              },
              icon: const Icon(Icons.mail_outline_rounded, size: 18),
              label: const Text('Email Merchant Support'),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () async {
                final uri = Uri.parse(RayvvinConfig.storefrontUrl);
                await launchUrl(uri, mode: LaunchMode.externalApplication);
              },
              icon: const Icon(Icons.open_in_new_rounded, size: 18),
              label: const Text('Visit Rayvvin UK Marketplace'),
            ),
          ],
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
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 36),
        children: [
          // Editorial Storefront Identity Card
          Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: isDark
                  ? RayvvinColors.darkSurface
                  : RayvvinColors.lightSurface,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: isDark
                    ? RayvvinColors.darkLine
                    : RayvvinColors.lightLine,
              ),
              boxShadow: isDark
                  ? null
                  : [
                      BoxShadow(
                        color: RayvvinColors.pine.withValues(alpha: 0.05),
                        blurRadius: 18,
                        offset: const Offset(0, 6),
                      ),
                    ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Subtle storefront cover strip
                SizedBox(
                  height: 92,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if ((shop?.bannerUrl ?? '').isNotEmpty)
                        SafeProduceImage(
                          url: shop!.bannerUrl,
                          width: double.infinity,
                          height: 92,
                          radius: 0,
                        )
                      else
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
                              RayvvinColors.pine.withValues(alpha: 0.25),
                              RayvvinColors.pine.withValues(alpha: 0.78),
                            ],
                          ),
                        ),
                      ),
                      Positioned(
                        right: 12,
                        top: 12,
                        child: StatusBadge(status: session.tradingStatus),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                  child: Row(
                    children: [
                      if ((shop?.logoUrl ?? '').isNotEmpty)
                        SafeProduceImage(
                          url: shop!.logoUrl,
                          width: 54,
                          height: 54,
                          radius: 15,
                        )
                      else
                        Container(
                          width: 54,
                          height: 54,
                          decoration: BoxDecoration(
                            color: RayvvinColors.pine,
                            borderRadius: BorderRadius.circular(15),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            id?.initials ?? 'RV',
                            style: const TextStyle(
                              color: RayvvinColors.mintBright,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              shop?.name ?? 'Your UK Shop',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.3,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              specialtyLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12.5, color: muted),
                            ),
                            const SizedBox(height: 5),
                            Row(
                              children: [
                                Icon(
                                  Icons.location_on_outlined,
                                  size: 14,
                                  color: muted,
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    shop?.locationLabel ?? 'United Kingdom',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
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
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: RayvvinColors.mint,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      'FSA ${shop.foodHygieneRating}',
                                      style: const TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w800,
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
              ],
            ),
          ),
          const SizedBox(height: 22),

          const SectionHeading(
            title: 'UK Shop Operations',
            subtitle: 'Storefront profile, fulfilment, shoppers & promos',
          ),
          const SizedBox(height: 10),

          HairlineCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                _HubTile(
                  icon: Icons.storefront_outlined,
                  title: 'Shop Profile & Opening Hours',
                  subtitle: 'Logo, cover banner, UK postcode, FSA rating & VAT',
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
                  title: 'UK Dispatch & Click-and-Collect',
                  subtitle:
                      'Outgoing shipments, chilled couriers & local van rules',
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
                  subtitle: 'Repeat buyers, lifetime £ spend & order history',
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
                  subtitle: 'Create discount vouchers for your UK customers',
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
          const SizedBox(height: 22),

          const SectionHeading(
            title: 'Preferences & Account',
            subtitle: 'Appearance, password & merchant help',
          ),
          const SizedBox(height: 10),

          HairlineCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                SwitchListTile.adaptive(
                  secondary: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: isDark
                          ? RayvvinColors.darkSubtle
                          : RayvvinColors.mint,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      isDark
                          ? Icons.dark_mode_outlined
                          : Icons.light_mode_outlined,
                      size: 20,
                      color: isDark
                          ? RayvvinColors.mintBright
                          : RayvvinColors.pine,
                    ),
                  ),
                  title: const Text(
                    'Dark Appearance',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    isDark ? 'Obsidian Pine active' : 'Warm Sunlit Linen active',
                    style: TextStyle(fontSize: 12, color: muted),
                  ),
                  value: isDark,
                  onChanged: (_) => session.toggleTheme(),
                ),
                const Divider(height: 1),
                _HubTile(
                  icon: Icons.lock_reset_outlined,
                  title: 'Change Password',
                  subtitle: id?.email ?? 'Merchant login security',
                  onTap: _openChangePasswordSheet,
                ),
                const Divider(height: 1),
                _HubTile(
                  icon: Icons.help_outline_rounded,
                  title: 'Rayvvin Merchant Help',
                  subtitle: 'UK courier, cold-chain & GBP settlement support',
                  onTap: _openMerchantHelpSheet,
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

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
                color: RayvvinColors.danger.withValues(alpha: 0.35),
              ),
              minimumSize: const Size(double.infinity, 48),
            ),
            icon: const Icon(Icons.logout_rounded, size: 18),
            label: const Text('Sign Out'),
          ),
          const SizedBox(height: 16),
          Center(
            child: Text(
              'Rayvvin Merchant UK · Version 1.0',
              style: TextStyle(fontSize: 11.5, color: muted),
            ),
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
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: isDark ? RayvvinColors.darkSubtle : RayvvinColors.mint,
          borderRadius: BorderRadius.circular(12),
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
