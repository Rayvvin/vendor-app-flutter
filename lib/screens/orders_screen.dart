import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/rayvvin_theme.dart';
import '../core/uk_constants.dart';
import '../models/merchant_models.dart';
import '../services/rayvvin_api.dart';
import '../state/merchant_session.dart';
import '../widgets/studio_widgets.dart';
import 'order_workbench_screen.dart';

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  final _searchCtrl = TextEditingController();
  bool _loading = true;
  String _filter = 'all';
  List<OrderRecord> _orders = [];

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
      final rows = await RayvvinApi.instance.fetchShopOrders(storeId);
      if (!mounted) return;
      setState(() => _orders = rows);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<OrderRecord> get _filtered {
    final q = _searchCtrl.text.trim().toLowerCase();
    return _orders.where((o) {
      switch (_filter) {
        case 'to_pack':
          if (!o.needsPacking) return false;
          break;
        case 'fulfilled':
          if (o.fulfillmentStatus != 'fulfilled' || o.status == 'canceled') {
            return false;
          }
          break;
        case 'shipped':
          if (o.fulfillmentStatus != 'shipped' || o.status == 'canceled') {
            return false;
          }
          break;
        case 'completed':
          if (o.status != 'completed') return false;
          break;
        case 'canceled':
          if (o.status != 'canceled') return false;
          break;
      }
      if (q.isNotEmpty) {
        final inId = '#${o.displayId}'.contains(q) || '${o.displayId}'.contains(q);
        final inEmail = o.email.toLowerCase().contains(q);
        final inCity = (o.shippingCity ?? '').toLowerCase().contains(q);
        final inPost = (o.shippingPostcode ?? '').toLowerCase().contains(q);
        if (!inId && !inEmail && !inCity && !inPost) return false;
      }
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? RayvvinColors.darkMutedInk : RayvvinColors.lightMutedInk;

    final toPackCount = _orders.where((o) => o.needsPacking).length;
    final dispatchedCount = _orders
        .where((o) => o.fulfillmentStatus == 'shipped' && o.status != 'canceled')
        .length;
    final totalGbpPence = _orders
        .where((o) => o.status != 'canceled')
        .fold<int>(0, (s, o) => s + o.totalPence);
    final visible = _filtered;

    final filters = [
      ('all', 'All (${_orders.length})'),
      ('to_pack', 'To Pack ($toPackCount)'),
      ('fulfilled', 'Packed'),
      ('shipped', 'Dispatched ($dispatchedCount)'),
      ('completed', 'Completed'),
      ('canceled', 'Cancelled'),
    ];

    return RefreshIndicator(
      onRefresh: () async {
        final session = context.read<MerchantSession>();
        await _load();
        await session.refreshBadges();
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
        children: [
          SectionHeading(
            title: 'UK Orders',
            subtitle:
                '${_orders.length} total · ${formatPence(totalGbpPence, 'gbp')} gross',
          ),
          const SizedBox(height: 14),

          // Compact Summary Strip
          HairlineCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            child: Row(
              children: [
                _OrderStatCell(
                  label: 'TO PACK',
                  value: '$toPackCount',
                  accent: toPackCount > 0 ? RayvvinColors.terracotta : null,
                ),
                _StatDivider(),
                _OrderStatCell(
                  label: 'IN TRANSIT',
                  value: '$dispatchedCount',
                ),
                _StatDivider(),
                _OrderStatCell(
                  label: 'GBP VOLUME',
                  value: formatPence(totalGbpPence, 'gbp'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Rounded Pill Search Bar
          TextField(
            controller: _searchCtrl,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Search #order, shopper email, or postcode…',
              prefixIcon: const Icon(Icons.search_rounded, size: 20),
              suffixIcon: _searchCtrl.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: () {
                        _searchCtrl.clear();
                        setState(() {});
                      },
                    )
                  : null,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(999),
                borderSide: BorderSide(color: Theme.of(context).dividerColor),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(999),
                borderSide: BorderSide(color: Theme.of(context).dividerColor),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(999),
                borderSide: const BorderSide(
                  color: RayvvinColors.pine,
                  width: 1.5,
                ),
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 12,
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Sleek Horizontal Status Pills
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: filters.map((f) {
                final selected = _filter == f.$1;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: InkWell(
                    onTap: () => setState(() => _filter = f.$1),
                    borderRadius: BorderRadius.circular(999),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? (f.$1 == 'to_pack'
                                ? RayvvinColors.terracotta
                                : RayvvinColors.pine)
                            : (isDark
                                ? RayvvinColors.darkSurface
                                : RayvvinColors.lightSurface),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: selected
                              ? Colors.transparent
                              : Theme.of(context).dividerColor,
                        ),
                      ),
                      child: Text(
                        f.$2,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: selected
                              ? Colors.white
                              : (isDark
                                  ? RayvvinColors.darkInk
                                  : RayvvinColors.pine),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 14),

          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 56),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (visible.isEmpty)
            EmptyStateCard(
              icon: Icons.local_shipping_outlined,
              title: _orders.isEmpty
                  ? 'No UK shopper orders yet'
                  : 'No orders in this queue',
              description: _orders.isEmpty
                  ? 'Once diaspora shoppers checkout from your shop in £ GBP, orders arrive here ready to pack.'
                  : 'Switch queue filter or clear search to view other orders.',
              action: _filter != 'all' || _searchCtrl.text.isNotEmpty
                  ? OutlinedButton(
                      onPressed: () {
                        _searchCtrl.clear();
                        setState(() => _filter = 'all');
                      },
                      child: const Text('Show All Orders'),
                    )
                  : null,
            )
          else
            ...visible.map((o) {
              final loc = [o.shippingCity ?? '', o.shippingPostcode ?? '']
                  .where((s) => s.trim().isNotEmpty)
                  .join(' · ');
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: HairlineCard(
                  accentTopColor:
                      o.needsPacking ? RayvvinColors.terracotta : null,
                  padding: const EdgeInsets.all(15),
                  onTap: () async {
                    final session = context.read<MerchantSession>();
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => OrderWorkbenchScreen(orderId: o.id),
                      ),
                    );
                    await _load();
                    await session.refreshBadges();
                  },
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            '#${o.displayId}',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.2,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            formatPence(o.totalPence, o.currencyCode),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          StatusBadge(
                            status: o.status == 'canceled'
                                ? 'canceled'
                                : o.fulfillmentStatus,
                          ),
                          StatusBadge(status: o.paymentStatus),
                          if (o.paymentRailLabel != null)
                            StatusBadge(
                              status: o.paymentRailLabel!.startsWith('Crypto')
                                  ? 'crypto'
                                  : 'active',
                              customLabel: o.paymentRailLabel,
                              showDot: false,
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Icon(
                            Icons.person_outline_rounded,
                            size: 15,
                            color: muted,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              o.email.isEmpty ? 'Guest UK Shopper' : o.email,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Text(
                            formatUkDate(o.createdAt),
                            style: TextStyle(fontSize: 11.5, color: muted),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(
                            Icons.location_on_outlined,
                            size: 15,
                            color: muted,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              loc.isEmpty ? 'United Kingdom' : loc,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12, color: muted),
                            ),
                          ),
                          Text(
                            '${o.itemsCount} item${o.itemsCount == 1 ? '' : 's'}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: isDark
                                  ? RayvvinColors.mintBright
                                  : RayvvinColors.teal,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 18,
                            color: muted,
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
    );
  }
}

class _OrderStatCell extends StatelessWidget {
  const _OrderStatCell({
    required this.label,
    required this.value,
    this.accent,
  });

  final String label;
  final String value;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).brightness == Brightness.dark
        ? RayvvinColors.darkMutedInk
        : RayvvinColors.lightMutedInk;
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.9,
              color: muted,
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: accent,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 30,
      margin: const EdgeInsets.symmetric(horizontal: 10),
      color: Theme.of(context).dividerColor,
    );
  }
}
