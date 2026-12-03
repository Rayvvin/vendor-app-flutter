import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/rayvvin_theme.dart';
import '../state/merchant_session.dart';
import '../widgets/studio_widgets.dart';
import 'catalogue_screen.dart';
import 'orders_screen.dart';
import 'overview_screen.dart';
import 'shop_hub_screen.dart';
import 'treasury_screen.dart';

class MerchantHomeShell extends StatefulWidget {
  const MerchantHomeShell({super.key});

  @override
  State<MerchantHomeShell> createState() => _MerchantHomeShellState();
}

class _MerchantHomeShellState extends State<MerchantHomeShell> {
  int _tabIndex = 0;

  void _openTradingStatusSheet(MerchantSession session) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              session.identity?.shop?.name ?? 'Your UK Shop',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            const Text(
              'Choose how your shop appears live to Rayvvin UK shoppers.',
              style: TextStyle(fontSize: 13, color: RayvvinColors.lightMutedInk),
            ),
            const SizedBox(height: 16),
            ...[
              (
                'open',
                'Open & Accepting Orders',
                'Normal UK courier dispatch & Click-and-Collect',
                const Color(0xFF16A34A),
              ),
              (
                'busy',
                'Busy Prep Window',
                'Shoppers see a slight extra packing lead time',
                RayvvinColors.terracotta,
              ),
              (
                'paused',
                'Temporarily Paused',
                'Pause new online baskets during restock or holiday',
                RayvvinColors.danger,
              ),
            ].map((opt) {
              final active = session.tradingStatus == opt.$1;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(
                      color: active
                          ? RayvvinColors.teal
                          : Theme.of(context).dividerColor,
                      width: active ? 1.5 : 1,
                    ),
                  ),
                  leading: Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: opt.$4,
                      shape: BoxShape.circle,
                    ),
                  ),
                  title: Text(
                    opt.$2,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  subtitle: Text(
                    opt.$3,
                    style: const TextStyle(fontSize: 12),
                  ),
                  trailing: active
                      ? const Icon(
                          Icons.check_circle_rounded,
                          color: RayvvinColors.teal,
                        )
                      : null,
                  onTap: () async {
                    Navigator.pop(ctx);
                    await session.setTradingStatus(opt.$1);
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Shop status updated: ${opt.$2}')),
                      );
                    }
                  },
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<MerchantSession>();
    final shop = session.identity?.shop;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? RayvvinColors.darkMutedInk : RayvvinColors.lightMutedInk;

    Color statusDot = const Color(0xFF16A34A);
    String statusText = 'Open';
    if (session.tradingStatus == 'busy') {
      statusDot = RayvvinColors.terracotta;
      statusText = 'Busy';
    } else if (session.tradingStatus == 'paused') {
      statusDot = RayvvinColors.danger;
      statusText = 'Paused';
    }

    final pages = [
      OverviewScreen(
        onJumpToTab: (i) => setState(() => _tabIndex = i),
        onOpenStatusSheet: () => _openTradingStatusSheet(session),
      ),
      const OrdersScreen(),
      const CatalogueScreen(),
      const TreasuryScreen(),
      const ShopHubScreen(),
    ];

    final navItems = [
      (
        icon: Icons.grid_view_outlined,
        activeIcon: Icons.grid_view_rounded,
        label: 'Desk',
        badge: 0,
      ),
      (
        icon: Icons.shopping_bag_outlined,
        activeIcon: Icons.shopping_bag_rounded,
        label: 'Orders',
        badge: session.ordersToPack,
      ),
      (
        icon: Icons.inventory_2_outlined,
        activeIcon: Icons.inventory_2_rounded,
        label: 'Catalogue',
        badge: session.lowStockCount,
      ),
      (
        icon: Icons.account_balance_wallet_outlined,
        activeIcon: Icons.account_balance_wallet_rounded,
        label: 'Payouts',
        badge: 0,
      ),
      (
        icon: Icons.storefront_outlined,
        activeIcon: Icons.storefront_rounded,
        label: 'Shop',
        badge: 0,
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 62,
        titleSpacing: 16,
        title: Row(
          children: [
            // Crisp shop emblem / photo
            if ((shop?.logoUrl ?? '').isNotEmpty)
              SafeProduceImage(
                url: shop!.logoUrl,
                width: 38,
                height: 38,
                radius: 12,
              )
            else
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: RayvvinColors.pine,
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: Text(
                  session.identity?.initials ?? 'RV',
                  style: const TextStyle(
                    color: RayvvinColors.mintBright,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    shop?.name ?? 'Rayvvin Merchant',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
                  ),
                  Text(
                    shop?.locationLabel ?? 'United Kingdom · £ GBP',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: muted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          // Tactile Live Shop Status Pill
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => _openTradingStatusSheet(session),
              borderRadius: BorderRadius.circular(999),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                decoration: BoxDecoration(
                  color: statusDot.withValues(alpha: isDark ? 0.20 : 0.12),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: statusDot.withValues(alpha: 0.30),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: statusDot,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      statusText,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: isDark ? Colors.white : RayvvinColors.pine,
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 16,
                      color: isDark ? Colors.white70 : RayvvinColors.pine,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          IconButton(
            tooltip: 'Toggle Theme',
            onPressed: session.toggleTheme,
            icon: Icon(
              isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
              size: 20,
            ),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: IndexedStack(index: _tabIndex, children: pages),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: isDark ? RayvvinColors.darkSurface : RayvvinColors.lightSurface,
          border: Border(
            top: BorderSide(
              color: isDark
                  ? RayvvinColors.darkLine
                  : RayvvinColors.lightLine.withValues(alpha: 0.9),
            ),
          ),
          boxShadow: isDark
              ? null
              : [
                  BoxShadow(
                    color: RayvvinColors.pine.withValues(alpha: 0.05),
                    blurRadius: 18,
                    offset: const Offset(0, -4),
                  ),
                ],
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 6, 6, 8),
            child: Row(
              children: List.generate(navItems.length, (i) {
                final item = navItems[i];
                final active = i == _tabIndex;
                final activeFg =
                    isDark ? RayvvinColors.mintBright : RayvvinColors.pine;
                final inactiveFg =
                    isDark ? RayvvinColors.darkMutedInk : RayvvinColors.lightMutedInk;

                return Expanded(
                  child: InkWell(
                    onTap: () => setState(() => _tabIndex = i),
                    borderRadius: BorderRadius.circular(14),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: active
                                  ? (isDark
                                      ? RayvvinColors.teal.withValues(alpha: 0.28)
                                      : RayvvinColors.mint)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Icon(
                                  active ? item.activeIcon : item.icon,
                                  size: 22,
                                  color: active ? activeFg : inactiveFg,
                                ),
                                if (item.badge > 0)
                                  Positioned(
                                    top: -5,
                                    right: -10,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 4.5,
                                        vertical: 1,
                                      ),
                                      decoration: BoxDecoration(
                                        color: i == 1
                                            ? RayvvinColors.terracotta
                                            : RayvvinColors.teal,
                                        borderRadius: BorderRadius.circular(999),
                                      ),
                                      child: Text(
                                        item.badge > 99 ? '99+' : '${item.badge}',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 9,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            item.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight:
                                  active ? FontWeight.w800 : FontWeight.w500,
                              color: active ? activeFg : inactiveFg,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }
}
