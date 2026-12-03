import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../core/rayvvin_theme.dart';
import '../core/uk_constants.dart';
import '../models/merchant_models.dart';
import '../services/rayvvin_api.dart';
import '../state/merchant_session.dart';
import '../widgets/studio_widgets.dart';
import 'order_workbench_screen.dart';
import 'product_composer_screen.dart';

class OverviewScreen extends StatefulWidget {
  const OverviewScreen({
    super.key,
    required this.onJumpToTab,
    required this.onOpenStatusSheet,
  });

  final ValueChanged<int> onJumpToTab;
  final VoidCallback onOpenStatusSheet;

  @override
  State<OverviewScreen> createState() => _OverviewScreenState();
}

class _OverviewScreenState extends State<OverviewScreen> {
  bool _loading = true;
  String _range = '30d';
  List<OrderRecord> _orders = [];
  List<ProductRecord> _products = [];
  double _gbpBalance = 0;
  bool _hasUkBank = false;
  String? _restockingVarId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final session = context.read<MerchantSession>();
    final id = session.identity;
    if (id == null || id.storeId == null) {
      setState(() => _loading = false);
      return;
    }
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        RayvvinApi.instance.fetchShopOrders(id.storeId!),
        RayvvinApi.instance.fetchShopProducts(id.storeId!),
        RayvvinApi.instance.fetchTreasury(id),
      ]);
      final orders = results[0] as List<OrderRecord>;
      final products = results[1] as List<ProductRecord>;
      final treasury = results[2] as Map<String, dynamic>;
      final accounts = treasury['accounts'] as List<WalletAccountRecord>;
      final gbp = accounts.where((a) => a.currency == 'gbp').firstOrNull ??
          accounts.firstOrNull;

      if (!mounted) return;
      setState(() {
        _orders = orders;
        _products = products;
        _gbpBalance = gbp?.balance ?? 0;
        _hasUkBank = treasury['bankAccount'] != null;
      });
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<OrderRecord> get _rangeOrders {
    if (_range == 'all') return _orders;
    final days = _range == '7d' ? 7 : _range == '30d' ? 30 : 90;
    final cutoff = DateTime.now().subtract(Duration(days: days));
    return _orders.where((o) => o.createdAt.isAfter(cutoff)).toList();
  }

  Future<void> _quickRestock(ProductRecord p, VariantRecord v) async {
    setState(() => _restockingVarId = v.id);
    try {
      final nextQty = v.inventoryQuantity + 10;
      await RayvvinApi.instance.updateVariantStock(v.id, nextQty);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Restocked "${p.title}" to $nextQty units.')),
      );
      await _load();
      if (mounted) await context.read<MerchantSession>().refreshBadges();
    } finally {
      if (mounted) setState(() => _restockingVarId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<MerchantSession>();
    final id = session.identity;
    final shop = id?.shop;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? RayvvinColors.darkMutedInk : RayvvinColors.lightMutedInk;

    final filtered = _rangeOrders.where((o) => o.status != 'canceled').toList();
    final grossPence = filtered.fold<int>(0, (sum, o) => sum + o.totalPence);
    final toPack = _orders.where((o) => o.needsPacking).toList();
    final publishedCount = _products.where((p) => p.status == 'published').length;

    // Build daily GBP points for chart (safe DateFormat without crashing)
    final dailyMap = <String, double>{};
    final dailyLabels = <String, String>{};
    final sorted = [...filtered]
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    for (final o in sorted) {
      final local = o.createdAt.toLocal();
      final key = DateFormat('yyyy-MM-dd').format(local);
      dailyMap[key] = (dailyMap[key] ?? 0) + (o.totalPence / 100.0);
      dailyLabels[key] = DateFormat('dd MMM').format(local);
    }
    final chartKeys = dailyMap.keys.toList();
    final chartPoints = chartKeys.map((k) => dailyMap[k]!).toList();
    final chartLabels = chartKeys.map((k) => dailyLabels[k]!).toList();

    // Low stock entries
    final lowStockEntries = <(ProductRecord, VariantRecord)>[];
    for (final p in _products) {
      for (final v in p.variants) {
        if (v.inventoryQuantity <= 5) lowStockEntries.add((p, v));
      }
    }
    lowStockEntries
        .sort((a, b) => a.$2.inventoryQuantity.compareTo(b.$2.inventoryQuantity));

    final checks = [
      (
        'Add UK street address & postcode',
        (shop?.address.isNotEmpty ?? false) &&
            ((shop?.postcode.isNotEmpty ?? false) ||
                (shop?.city.isNotEmpty ?? false)),
        () => widget.onJumpToTab(4),
      ),
      (
        'Publish produce priced in GBP (£)',
        publishedCount > 0,
        () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ProductComposerScreen()),
            ).then((_) => _load()),
      ),
      (
        'Set UK courier or Click & Collect modes',
        (shop?.deliveryModes.isNotEmpty ?? false),
        () => widget.onJumpToTab(4),
      ),
      (
        'Link UK bank Sort Code for payouts',
        _hasUkBank,
        () => widget.onJumpToTab(3),
      ),
    ];
    final doneChecks = checks.where((c) => c.$2).length;

    final hr = DateTime.now().hour;
    final greet =
        hr < 12 ? 'Good morning' : hr < 18 ? 'Good afternoon' : 'Good evening';

    return RefreshIndicator(
      onRefresh: () async {
        final s = context.read<MerchantSession>();
        await _load();
        await s.refreshBadges();
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
        children: [
          // Editorial Greeting
          Text(
            '$greet, ${id?.firstName ?? 'Merchant'}',
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 14),

          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 64),
              child: Center(child: CircularProgressIndicator()),
            )
          else ...[
            // Hero Botanical Pine Revenue Card
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFF0E3E36),
                    RayvvinColors.pine,
                    Color(0xFF061E1A),
                  ],
                ),
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: RayvvinColors.pine.withValues(alpha: 0.24),
                    blurRadius: 24,
                    offset: const Offset(0, 12),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text(
                        'GROSS SALES · £ GBP',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.3,
                          color: RayvvinColors.mintBright,
                        ),
                      ),
                      const Spacer(),
                      // Period Selector Pills inside hero
                      Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: ['7d', '30d', '90d', 'all'].map((r) {
                            final active = _range == r;
                            return GestureDetector(
                              onTap: () => setState(() => _range = r),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 160),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: active
                                      ? Colors.white
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  r.toUpperCase(),
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: active
                                        ? RayvvinColors.pine
                                        : Colors.white70,
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      formatPence(grossPence, 'gbp'),
                      style: const TextStyle(
                        fontSize: 36,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: -1.0,
                        height: 1.05,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${filtered.length} UK order${filtered.length == 1 ? '' : 's'} · ${toPack.length} awaiting dispatch',
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.white.withValues(alpha: 0.76),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.10),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: () => widget.onJumpToTab(3),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'GBP WALLET',
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.9,
                                    color: Colors.white.withValues(alpha: 0.62),
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  formatPounds(_gbpBalance, 'gbp'),
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        Container(
                          width: 1,
                          height: 30,
                          color: Colors.white.withValues(alpha: 0.14),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: InkWell(
                            onTap: () => widget.onJumpToTab(2),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'LIVE PRODUCE',
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.9,
                                    color: Colors.white.withValues(alpha: 0.62),
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '$publishedCount of ${_products.length} items',
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // 4-Tile Native Merchant Quick Action Dock
            Row(
              children: [
                MerchantQuickAction(
                  icon: Icons.add_box_outlined,
                  label: 'Add Item',
                  accentColor: RayvvinColors.terracotta,
                  onTap: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const ProductComposerScreen(),
                      ),
                    );
                    _load();
                  },
                ),
                const SizedBox(width: 10),
                MerchantQuickAction(
                  icon: Icons.local_shipping_outlined,
                  label: 'Pack Orders',
                  badgeCount: toPack.length,
                  onTap: () => widget.onJumpToTab(1),
                ),
                const SizedBox(width: 10),
                MerchantQuickAction(
                  icon: Icons.currency_pound_rounded,
                  label: 'Withdraw',
                  accentColor: RayvvinColors.teal,
                  onTap: () => widget.onJumpToTab(3),
                ),
                const SizedBox(width: 10),
                MerchantQuickAction(
                  icon: Icons.storefront_outlined,
                  label: 'Shop Status',
                  onTap: widget.onOpenStatusSheet,
                ),
              ],
            ),

            // Urgent Packing Callout Banner
            if (toPack.isNotEmpty) ...[
              const SizedBox(height: 16),
              InkWell(
                onTap: () => widget.onJumpToTab(1),
                borderRadius: BorderRadius.circular(18),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: isDark
                        ? RayvvinColors.terracotta.withValues(alpha: 0.16)
                        : RayvvinColors.terracottaTint,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: RayvvinColors.terracotta.withValues(alpha: 0.30),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: RayvvinColors.terracotta,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.inventory_outlined,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${toPack.length} UK order${toPack.length == 1 ? '' : 's'} ready to pack',
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              'Tap to book Royal Mail, DPD Chilled or Click & Collect',
                              style: TextStyle(fontSize: 12, color: muted),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: RayvvinColors.terracotta,
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 18),

            // GBP Sales Chart Card
            HairlineCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'GBP Sales Trend',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.2,
                        ),
                      ),
                      Text(
                        _range == 'all'
                            ? 'All time'
                            : 'Last ${_range.replaceAll('d', ' days')}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: muted,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  GbpRevenueChart(points: chartPoints, labels: chartLabels),
                ],
              ),
            ),

            // UK Shop Launch Readiness Card (only if incomplete)
            if (doneChecks < checks.length) ...[
              const SizedBox(height: 18),
              HairlineCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Shop Setup Checklist',
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          '$doneChecks of ${checks.length}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: RayvvinColors.teal,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: doneChecks / checks.length,
                        minHeight: 6,
                        color: RayvvinColors.teal,
                        backgroundColor: isDark
                            ? RayvvinColors.darkSubtle
                            : RayvvinColors.lightSubtle,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...checks.map(
                      (c) => ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        onTap: c.$3,
                        leading: Icon(
                          c.$2
                              ? Icons.check_circle_rounded
                              : Icons.radio_button_unchecked_rounded,
                          size: 20,
                          color: c.$2 ? RayvvinColors.teal : muted,
                        ),
                        title: Text(
                          c.$1,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                            decoration: c.$2 ? TextDecoration.lineThrough : null,
                            color: c.$2 ? muted : null,
                          ),
                        ),
                        trailing: Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: muted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // Recent Orders
            const SizedBox(height: 22),
            SectionHeading(
              title: 'Recent Orders',
              subtitle: 'Tap any order to pack & dispatch',
              trailing: TextButton(
                onPressed: () => widget.onJumpToTab(1),
                child: const Text(
                  'View all',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
              ),
            ),
            const SizedBox(height: 10),
            if (_orders.isEmpty)
              const EmptyStateCard(
                icon: Icons.shopping_bag_outlined,
                title: 'No orders yet',
                description:
                    'UK shopper baskets placed on Rayvvin appear here ready for packing.',
              )
            else
              HairlineCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    for (int i = 0; i < _orders.take(5).length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      _RecentOrderTile(
                        order: _orders[i],
                        muted: muted,
                        onTap: () async {
                          await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  OrderWorkbenchScreen(orderId: _orders[i].id),
                            ),
                          );
                          _load();
                        },
                      ),
                    ],
                  ],
                ),
              ),

            // Low-Stock Watchlist
            if (lowStockEntries.isNotEmpty) ...[
              const SizedBox(height: 22),
              const SectionHeading(
                title: 'Low-Stock Watchlist',
                subtitle: 'Tap +10 to restock fast',
              ),
              const SizedBox(height: 10),
              HairlineCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    for (int i = 0; i < lowStockEntries.take(5).length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      Builder(
                        builder: (_) {
                          final p = lowStockEntries[i].$1;
                          final v = lowStockEntries[i].$2;
                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 4,
                            ),
                            leading: SafeProduceImage(
                              url: p.thumbnail,
                              width: 44,
                              height: 44,
                              radius: 12,
                            ),
                            title: Text(
                              p.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text(
                              '${v.title} · Only ${v.inventoryQuantity} left',
                              style: const TextStyle(
                                fontSize: 12,
                                color: RayvvinColors.terracotta,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            trailing: FilledButton.tonal(
                              onPressed: _restockingVarId == v.id
                                  ? null
                                  : () => _quickRestock(p, v),
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(0, 34),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                              child: Text(
                                _restockingVarId == v.id ? '…' : '+10',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _RecentOrderTile extends StatelessWidget {
  const _RecentOrderTile({
    required this.order,
    required this.muted,
    required this.onTap,
  });

  final OrderRecord order;
  final Color muted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      title: Row(
        children: [
          Text(
            '#${order.displayId}',
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
          ),
          const SizedBox(width: 8),
          StatusBadge(
            status:
                order.status == 'canceled' ? 'canceled' : order.fulfillmentStatus,
          ),
          if (order.paymentRailLabel != null) ...[
            const SizedBox(width: 6),
            StatusBadge(
              status: order.paymentRailLabel!.startsWith('Crypto')
                  ? 'crypto'
                  : order.paymentStatus,
              customLabel: order.paymentRailLabel,
              showDot: false,
            ),
          ],
        ],
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(
          '${order.email.isEmpty ? 'UK Shopper' : order.email} · ${order.itemsCount} item${order.itemsCount == 1 ? '' : 's'}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 12.5, color: muted),
        ),
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            formatPence(order.totalPence, order.currencyCode),
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
          ),
          const SizedBox(height: 2),
          Text(
            formatUkDate(order.createdAt),
            style: TextStyle(fontSize: 11, color: muted),
          ),
        ],
      ),
    );
  }
}
