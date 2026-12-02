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
  });

  final ValueChanged<int> onJumpToTab;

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

    // Build daily GBP points for chart
    final dailyMap = <String, double>{};
    final dailyLabels = <String, String>{};
    final sorted = [...filtered]
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    for (final o in sorted) {
      final key = DateFormat('yyyy-MM-dd').format(o.createdAt.toLocal());
      dailyMap[key] = (dailyMap[key] ?? 0) + (o.totalPence / 100.0);
      dailyLabels[key] = DateFormat('dd MMM').format(o.createdAt.toLocal());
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
    lowStockEntries.sort((a, b) => a.$2.inventoryQuantity.compareTo(b.$2.inventoryQuantity));

    // Shop readiness checklist
    final checks = [
      (
        'Add UK street address & postcode',
        (shop?.address.isNotEmpty ?? false) &&
            ((shop?.postcode.isNotEmpty ?? false) || (shop?.city.isNotEmpty ?? false)),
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
        'Verify UK bank Sort Code for payouts',
        _hasUkBank,
        () => widget.onJumpToTab(3),
      ),
    ];
    final doneChecks = checks.where((c) => c.$2).length;

    final hr = DateTime.now().hour;
    final greet = hr < 12 ? 'Good morning' : hr < 18 ? 'Good afternoon' : 'Good evening';

    return RefreshIndicator(
      onRefresh: () async {
        final session = context.read<MerchantSession>();
        await _load();
        await session.refreshBadges();
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          // Greeting Banner
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${shop?.name ?? 'UK Shop'} · ${shop?.locationLabel ?? 'United Kingdom'}',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.4,
                        color: isDark ? RayvvinColors.mintBright : RayvvinColors.teal,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$greet, ${id?.firstName ?? 'Merchant'}',
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.4,
                      ),
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                onPressed: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const ProductComposerScreen()),
                  );
                  _load();
                },
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 40),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                ),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Add Item', style: TextStyle(fontSize: 12.5)),
              ),
            ],
          ),
          const SizedBox(height: 16),

          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(child: CircularProgressIndicator()),
            )
          else ...[
            // 2x2 Architectural GBP KPI Bento Grid
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.38,
              children: [
                _KpiTile(
                  label: 'SALES (${_range.toUpperCase()})',
                  value: formatPence(grossPence, 'gbp'),
                  sub: '${filtered.length} UK orders',
                  accent: RayvvinColors.teal,
                  onTap: () => widget.onJumpToTab(1),
                ),
                _KpiTile(
                  label: 'TO PACK',
                  value: '${toPack.length}',
                  sub: toPack.isNotEmpty ? 'Ready for dispatch' : 'All clear',
                  accent: toPack.isNotEmpty ? RayvvinColors.saffron : RayvvinColors.teal,
                  onTap: () => widget.onJumpToTab(1),
                ),
                _KpiTile(
                  label: 'GBP WALLET',
                  value: formatPounds(_gbpBalance, 'gbp'),
                  sub: _hasUkBank ? 'UK bank linked' : 'Add Sort Code',
                  accent: RayvvinColors.pine,
                  onTap: () => widget.onJumpToTab(3),
                ),
                _KpiTile(
                  label: 'CATALOGUE',
                  value: '$publishedCount / ${_products.length}',
                  sub: lowStockEntries.isNotEmpty
                      ? '${lowStockEntries.length} low stock'
                      : 'Stock healthy',
                  accent: lowStockEntries.isNotEmpty
                      ? RayvvinColors.saffron
                      : RayvvinColors.teal,
                  onTap: () => widget.onJumpToTab(2),
                ),
              ],
            ),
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
                        'GBP Sales Trajectory',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                      ),
                      Row(
                        children: ['7d', '30d', '90d', 'all'].map((r) {
                          final active = _range == r;
                          return Padding(
                            padding: const EdgeInsets.only(left: 4),
                            child: InkWell(
                              onTap: () => setState(() => _range = r),
                              borderRadius: BorderRadius.circular(6),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: active
                                      ? RayvvinColors.pine
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  r.toUpperCase(),
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: active ? Colors.white : muted,
                                  ),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  GbpRevenueChart(points: chartPoints, labels: chartLabels),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // UK Shop Readiness Card
            if (doneChecks < checks.length) ...[
              HairlineCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'UK Shop Readiness',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                        ),
                        Text(
                          '$doneChecks/${checks.length}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: RayvvinColors.teal,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: doneChecks / checks.length,
                        minHeight: 6,
                        color: RayvvinColors.teal,
                      ),
                    ),
                    const SizedBox(height: 10),
                    ...checks.map(
                      (c) => ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        onTap: c.$3,
                        leading: Icon(
                          c.$2
                              ? Icons.check_circle_rounded
                              : Icons.radio_button_unchecked_rounded,
                          size: 18,
                          color: c.$2 ? RayvvinColors.teal : muted,
                        ),
                        title: Text(
                          c.$1,
                          style: TextStyle(
                            fontSize: 13,
                            decoration: c.$2 ? TextDecoration.lineThrough : null,
                            color: c.$2 ? muted : null,
                          ),
                        ),
                        trailing: Icon(Icons.chevron_right_rounded, size: 18, color: muted),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
            ],

            // Packing Queue Preview
            SectionHeading(
              title: 'Recent Orders',
              subtitle: 'Tap an order to pack & book UK courier',
              trailing: TextButton(
                onPressed: () => widget.onJumpToTab(1),
                child: const Text('See all', style: TextStyle(fontSize: 12.5)),
              ),
            ),
            const SizedBox(height: 10),
            if (_orders.isEmpty)
              const EmptyStateCard(
                icon: Icons.shopping_bag_outlined,
                title: 'No orders yet',
                description: 'UK shopper baskets placed on Rayvvin appear here ready for packing.',
              )
            else
              HairlineCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: _orders.take(5).map((o) {
                    return ListTile(
                      onTap: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => OrderWorkbenchScreen(orderId: o.id),
                          ),
                        );
                        _load();
                      },
                      title: Row(
                        children: [
                          Text(
                            '#${o.displayId}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(width: 8),
                          StatusBadge(
                            status: o.status == 'canceled'
                                ? 'canceled'
                                : o.fulfillmentStatus,
                          ),
                        ],
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(
                          '${o.email} · ${o.itemsCount} item(s)',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: muted),
                        ),
                      ),
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            formatPence(o.totalPence, o.currencyCode),
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                          Text(
                            formatUkDate(o.createdAt),
                            style: TextStyle(fontSize: 10.5, color: muted),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),

            // Low-Stock Watchlist
            if (lowStockEntries.isNotEmpty) ...[
              const SizedBox(height: 20),
              SectionHeading(
                title: 'Low-Stock Watchlist',
                subtitle: 'Tap +10 to restock fresh & pantry items fast',
              ),
              const SizedBox(height: 10),
              HairlineCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: lowStockEntries.take(5).map((entry) {
                    final p = entry.$1;
                    final v = entry.$2;
                    return ListTile(
                      leading: SafeProduceImage(url: p.thumbnail, width: 42, height: 42),
                      title: Text(
                        p.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        '${v.title} · Only ${v.inventoryQuantity} left',
                        style: const TextStyle(
                          fontSize: 12,
                          color: RayvvinColors.saffron,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      trailing: OutlinedButton(
                        onPressed: _restockingVarId == v.id
                            ? null
                            : () => _quickRestock(p, v),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 34),
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                        ),
                        child: Text(
                          _restockingVarId == v.id ? '…' : '+10',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _KpiTile extends StatelessWidget {
  const _KpiTile({
    required this.label,
    required this.value,
    required this.sub,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final String value;
  final String sub;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).brightness == Brightness.dark
        ? RayvvinColors.darkMutedInk
        : RayvvinColors.lightMutedInk;

    return HairlineCard(
      accentTopColor: accent,
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.0,
              color: muted,
            ),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
              ),
            ),
          ),
          Text(
            sub,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11.5, color: muted),
          ),
        ],
      ),
    );
  }
}
