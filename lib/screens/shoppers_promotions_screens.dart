import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/rayvvin_theme.dart';
import '../core/uk_constants.dart';
import '../models/merchant_models.dart';
import '../services/rayvvin_api.dart';
import '../state/merchant_session.dart';
import '../widgets/studio_widgets.dart';
import 'order_workbench_screen.dart';

/* ═══════════════════════════════════════════════════════════════════════════
 * UK SHOPPERS DIRECTORY (Strictly Store-Scoped CRM)
 * ═══════════════════════════════════════════════════════════════════════════ */
class ShoppersDirectoryScreen extends StatefulWidget {
  const ShoppersDirectoryScreen({super.key});

  @override
  State<ShoppersDirectoryScreen> createState() =>
      _ShoppersDirectoryScreenState();
}

class _ShoppersDirectoryScreenState extends State<ShoppersDirectoryScreen> {
  final _searchCtrl = TextEditingController();
  bool _loading = true;
  List<ShopperSummary> _shoppers = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final storeId = context.read<MerchantSession>().identity?.storeId;
    if (storeId == null || storeId.isEmpty) {
      setState(() => _loading = false);
      return;
    }
    setState(() => _loading = true);
    try {
      final rows = await RayvvinApi.instance.fetchShopShoppers(storeId);
      if (!mounted) return;
      setState(() => _shoppers = rows);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _openShopperOrdersSheet(ShopperSummary s) {
    final muted = Theme.of(context).brightness == Brightness.dark
        ? RayvvinColors.darkMutedInk
        : RayvvinColors.lightMutedInk;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.58,
        maxChildSize: 0.88,
        builder: (_, ctrl) => ListView(
          controller: ctrl,
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
          children: [
            Text(
              s.displayName,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 2),
            Text(
              '${s.email} · ${s.lastLocation}',
              style: TextStyle(fontSize: 12.5, color: muted),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                StatusBadge(
                  status: 'active',
                  customLabel: '${s.orderCount} UK order(s)',
                ),
                const SizedBox(width: 8),
                StatusBadge(
                  status: 'published',
                  customLabel:
                      'Lifetime ${formatPence(s.totalSpentPence, 'gbp')}',
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Text(
              'Order History',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            ...s.orders.map(
              (o) => ListTile(
                contentPadding: EdgeInsets.zero,
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => OrderWorkbenchScreen(orderId: o.id),
                    ),
                  );
                },
                title: Row(
                  children: [
                    Text(
                      '#${o.displayId}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(width: 8),
                    StatusBadge(
                      status: o.status == 'canceled'
                          ? 'canceled'
                          : o.fulfillmentStatus,
                    ),
                  ],
                ),
                subtitle: Text(
                  '${formatUkDate(o.createdAt)} · ${o.itemsCount} item(s)',
                  style: TextStyle(fontSize: 12, color: muted),
                ),
                trailing: Text(
                  formatPence(o.totalPence, o.currencyCode),
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? RayvvinColors.darkMutedInk : RayvvinColors.lightMutedInk;
    final q = _searchCtrl.text.trim().toLowerCase();

    final visible = _shoppers.where((s) {
      if (q.isEmpty) return true;
      return s.displayName.toLowerCase().contains(q) ||
          s.email.toLowerCase().contains(q) ||
          s.lastLocation.toLowerCase().contains(q);
    }).toList();

    final repeatCount = _shoppers.where((s) => s.orderCount > 1).length;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'UK Shoppers Directory',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: [
            SectionHeading(
              title: 'Your Shop Buyers',
              subtitle:
                  '${_shoppers.length} total shoppers · $repeatCount repeat buyers',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _searchCtrl,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                hintText: 'Search shopper name, email, or UK postcode…',
                prefixIcon: Icon(Icons.search_rounded, size: 20),
              ),
            ),
            const SizedBox(height: 14),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (visible.isEmpty)
              const EmptyStateCard(
                icon: Icons.people_outline_rounded,
                title: 'No shoppers yet',
                description:
                    'UK diaspora customers who order from your shop appear here with their lifetime £ spend.',
              )
            else
              HairlineCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: visible.map((s) {
                    return ListTile(
                      onTap: () => _openShopperOrdersSheet(s),
                      leading: CircleAvatar(
                        backgroundColor: isDark
                            ? RayvvinColors.darkSubtle
                            : RayvvinColors.mint,
                        child: Text(
                          s.displayName.substring(0, 1).toUpperCase(),
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: isDark
                                ? RayvvinColors.mintBright
                                : RayvvinColors.pine,
                          ),
                        ),
                      ),
                      title: Text(
                        s.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(
                        '${s.lastLocation} · ${s.orderCount} order(s)',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: muted),
                      ),
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            formatPence(s.totalSpentPence, 'gbp'),
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            formatUkDate(s.lastOrderAt),
                            style: TextStyle(fontSize: 10.5, color: muted),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/* ═══════════════════════════════════════════════════════════════════════════
 * STORE PROMO CODES (£ / % — Scoped to UK Region)
 * ═══════════════════════════════════════════════════════════════════════════ */
class PromotionsScreen extends StatefulWidget {
  const PromotionsScreen({super.key});

  @override
  State<PromotionsScreen> createState() => _PromotionsScreenState();
}

class _PromotionsScreenState extends State<PromotionsScreen> {
  bool _loading = true;
  List<PromotionRecord> _promos = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final storeId = context.read<MerchantSession>().identity?.storeId;
    if (storeId == null || storeId.isEmpty) {
      setState(() => _loading = false);
      return;
    }
    setState(() => _loading = true);
    try {
      final rows = await RayvvinApi.instance.fetchStorePromotions(storeId);
      if (!mounted) return;
      setState(() => _promos = rows);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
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

  void _openCreatePromoSheet() {
    final storeId = context.read<MerchantSession>().identity?.storeId;
    if (storeId == null || storeId.isEmpty) return;

    final codeCtrl = TextEditingController();
    final valueCtrl = TextEditingController(text: '10');
    final descCtrl = TextEditingController();
    final limitCtrl = TextEditingController();
    String ruleType = 'percentage'; // percentage | fixed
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
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Create UK Store Promo Code',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: codeCtrl,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: 'Promo Code *',
                    hintText: 'e.g. SUNDAYJOLLOF10',
                    prefixIcon: Icon(Icons.local_offer_outlined, size: 18),
                  ),
                ),
                const SizedBox(height: 12),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(
                      value: 'percentage',
                      label: Text('% Percentage Off'),
                    ),
                    ButtonSegment(
                      value: 'fixed',
                      label: Text('£ Fixed GBP Off'),
                    ),
                  ],
                  selected: {ruleType},
                  onSelectionChanged: (s) =>
                      setSheet(() => ruleType = s.first),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: valueCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText: ruleType == 'percentage'
                              ? 'Percent Off (%)'
                              : 'Amount Off (£ GBP)',
                          prefixText: ruleType == 'fixed' ? '£ ' : null,
                          suffixText: ruleType == 'percentage' ? '%' : null,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: limitCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Usage Limit',
                          hintText: 'Unlimited',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: descCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Description (optional)',
                    hintText: 'e.g. Weekend fresh produce bundle offer',
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: busy
                      ? null
                      : () async {
                          final code = codeCtrl.text.trim();
                          final numVal =
                              double.tryParse(valueCtrl.text.trim()) ?? 0;
                          if (code.length < 3) {
                            _toast('Enter a promo code of at least 3 characters.',
                                error: true);
                            return;
                          }
                          if (numVal <= 0 ||
                              (ruleType == 'percentage' && numVal > 90)) {
                            _toast(
                              ruleType == 'percentage'
                                  ? 'Percentage must be between 1% and 90%.'
                                  : 'Enter a GBP discount amount above £0.00.',
                              error: true,
                            );
                            return;
                          }
                          final storedValue = ruleType == 'fixed'
                              ? (numVal * 100).round()
                              : numVal.round();

                          setSheet(() => busy = true);
                          try {
                            await RayvvinApi.instance.saveStorePromotion(
                              storeId: storeId,
                              code: code,
                              ruleType: ruleType,
                              value: storedValue,
                              description: descCtrl.text,
                              usageLimit:
                                  int.tryParse(limitCtrl.text.trim()),
                            );
                            if (ctx.mounted) Navigator.pop(ctx);
                            _toast('Promo code ${code.toUpperCase()} is live!');
                            await _load();
                            if (mounted) {
                              await context
                                  .read<MerchantSession>()
                                  .refreshBadges();
                            }
                          } catch (e) {
                            _toast('Could not create promo: $e', error: true);
                          } finally {
                            if (ctx.mounted) setSheet(() => busy = false);
                          }
                        },
                  icon: const Icon(Icons.check_rounded, size: 18),
                  label: Text(busy ? 'Creating…' : 'Launch Promo Code'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? RayvvinColors.darkMutedInk : RayvvinColors.lightMutedInk;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Store Promo Codes',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openCreatePromoSheet,
        backgroundColor: RayvvinColors.pine,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'New Promo',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 92),
          children: [
            SectionHeading(
              title: 'UK Voucher Campaigns',
              subtitle: 'Bound to Rayvvin United Kingdom (£ GBP) region',
            ),
            const SizedBox(height: 14),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_promos.isEmpty)
              EmptyStateCard(
                icon: Icons.local_offer_outlined,
                title: 'No store promo codes yet',
                description:
                    'Reward repeat UK diaspora shoppers with £ GBP off or percentage voucher codes.',
                action: FilledButton.icon(
                  onPressed: _openCreatePromoSheet,
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Create First Promo'),
                ),
              )
            else
              ..._promos.map((p) {
                final valLabel = p.ruleType == 'fixed'
                    ? '${formatPence(p.value, 'gbp')} off'
                    : '${p.value}% off';
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: HairlineCard(
                    accentTopColor:
                        p.isDisabled ? null : RayvvinColors.teal,
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? RayvvinColors.darkSubtle
                                    : RayvvinColors.mint,
                                borderRadius: BorderRadius.circular(7),
                              ),
                              child: Text(
                                p.code,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.7,
                                  color: isDark
                                      ? RayvvinColors.mintBright
                                      : RayvvinColors.pine,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              valLabel,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const Spacer(),
                            Switch(
                              value: !p.isDisabled,
                              onChanged: (active) async {
                                final session = context.read<MerchantSession>();
                                await RayvvinApi.instance
                                    .toggleStorePromotion(p.id, !active);
                                await _load();
                                await session.refreshBadges();
                              },
                            ),
                          ],
                        ),
                        if (p.description.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            p.description,
                            style: TextStyle(fontSize: 12.5, color: muted),
                          ),
                        ],
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              p.usageLimit != null
                                  ? 'Used ${p.usageCount} / ${p.usageLimit} times'
                                  : 'Used ${p.usageCount} time(s)',
                              style: TextStyle(fontSize: 11.5, color: muted),
                            ),
                            TextButton.icon(
                              onPressed: () async {
                                final session = context.read<MerchantSession>();
                                await RayvvinApi.instance
                                    .deleteStorePromotion(p.id);
                                _toast('Removed ${p.code}.');
                                await _load();
                                await session.refreshBadges();
                              },
                              style: TextButton.styleFrom(
                                foregroundColor: RayvvinColors.danger,
                              ),
                              icon: const Icon(Icons.delete_outline, size: 16),
                              label: const Text('Remove',
                                  style: TextStyle(fontSize: 12)),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}
