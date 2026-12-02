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
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            const Text(
              'Set your live UK trading status shown to Rayvvin shoppers.',
              style: TextStyle(fontSize: 12.5, color: RayvvinColors.lightMutedInk),
            ),
            const SizedBox(height: 14),
            ...[
              ('open', 'Shop Open', 'Accepting UK online orders & Click & Collect', Colors.green),
              ('busy', 'Busy Prep', 'Extended packing window during peak hours', RayvvinColors.saffron),
              ('paused', 'Orders Paused', 'Temporarily paused for holiday or restock', RayvvinColors.danger),
            ].map(
              (opt) => ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                leading: CircleAvatar(radius: 6, backgroundColor: opt.$4),
                title: Text(opt.$2, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                subtitle: Text(opt.$3, style: const TextStyle(fontSize: 12)),
                trailing: session.tradingStatus == opt.$1
                    ? const Icon(Icons.check_circle_rounded, color: RayvvinColors.teal)
                    : null,
                onTap: () async {
                  Navigator.pop(ctx);
                  await session.setTradingStatus(opt.$1);
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Status set to ${opt.$2}')),
                    );
                  }
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<MerchantSession>();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    Color statusDot = const Color(0xFF4ADE80);
    String statusText = 'Open';
    if (session.tradingStatus == 'busy') {
      statusDot = const Color(0xFFFBBF24);
      statusText = 'Busy';
    } else if (session.tradingStatus == 'paused') {
      statusDot = const Color(0xFFF87171);
      statusText = 'Paused';
    }

    final pages = [
      OverviewScreen(onJumpToTab: (i) => setState(() => _tabIndex = i)),
      const OrdersScreen(),
      const CatalogueScreen(),
      const TreasuryScreen(),
      const ShopHubScreen(),
    ];

    return Scaffold(
      appBar: AppBar(
        backgroundColor: RayvvinColors.pine,
        foregroundColor: Colors.white,
        titleSpacing: 16,
        title: Row(
          children: [
            const RayvvinWordmark(light: true, height: 21),
            const SizedBox(width: 10),
            InkWell(
              onTap: () => _openTradingStatusSheet(session),
              borderRadius: BorderRadius.circular(20),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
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
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                    const Icon(Icons.keyboard_arrow_down_rounded,
                        size: 15, color: Colors.white70),
                  ],
                ),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Toggle Light/Dark Mode',
            onPressed: session.toggleTheme,
            icon: Icon(
              isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
              size: 20,
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: IndexedStack(index: _tabIndex, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (i) => setState(() => _tabIndex = i),
        backgroundColor: isDark ? RayvvinColors.darkSurface : Colors.white,
        indicatorColor: RayvvinColors.teal.withValues(alpha: isDark ? 0.30 : 0.16),
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard_rounded),
            label: 'Desk',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: session.ordersToPack > 0,
              backgroundColor: RayvvinColors.saffron,
              label: Text('${session.ordersToPack}'),
              child: const Icon(Icons.shopping_bag_outlined),
            ),
            selectedIcon: Badge(
              isLabelVisible: session.ordersToPack > 0,
              backgroundColor: RayvvinColors.saffron,
              label: Text('${session.ordersToPack}'),
              child: const Icon(Icons.shopping_bag_rounded),
            ),
            label: 'Orders',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: session.lowStockCount > 0,
              backgroundColor: RayvvinColors.teal,
              label: Text('${session.lowStockCount}'),
              child: const Icon(Icons.inventory_2_outlined),
            ),
            selectedIcon: const Icon(Icons.inventory_2_rounded),
            label: 'Catalogue',
          ),
          const NavigationDestination(
            icon: Icon(Icons.currency_pound_rounded),
            selectedIcon: Icon(Icons.account_balance_wallet_rounded),
            label: 'Payouts',
          ),
          const NavigationDestination(
            icon: Icon(Icons.storefront_outlined),
            selectedIcon: Icon(Icons.storefront_rounded),
            label: 'Shop',
          ),
        ],
      ),
    );
  }
}
