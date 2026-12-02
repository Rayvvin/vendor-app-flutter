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
  String _filter = 'all'; // all | to_pack | fulfilled | shipped | completed | canceled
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
      ('to_pack', 'Needs Packing ($toPackCount)'),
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
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          SectionHeading(
            title: 'UK Orders Queue',
            subtitle:
                '${_orders.length} orders · ${formatPence(totalGbpPence, 'gbp')} total volume',
          ),
          const SizedBox(height: 12),

          // Quick strip KPIs
          Row(
            children: [
              Expanded(
                child: HairlineCard(
                  accentTopColor: toPackCount > 0
                      ? RayvvinColors.saffron
                      : RayvvinColors.teal,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'TO PACK',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1,
                          color: muted,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '$toPackCount',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: HairlineCard(
                  accentTopColor: RayvvinColors.sky,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'IN TRANSIT',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1,
                          color: muted,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '$dispatchedCount',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: HairlineCard(
                  accentTopColor: RayvvinColors.pine,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'GBP GROSS',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1,
                          color: muted,
                        ),
                      ),
                      const SizedBox(height: 3),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          formatPence(totalGbpPence, 'gbp'),
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Search input
          TextField(
            controller: _searchCtrl,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Search #order ID, shopper email, or UK postcode…',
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
            ),
          ),
          const SizedBox(height: 12),

          // Status Filter Chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: filters.map((f) {
                final selected = _filter == f.$1;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(f.$2, style: const TextStyle(fontSize: 12)),
                    selected: selected,
                    onSelected: (_) => setState(() => _filter = f.$1),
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
                padding: const EdgeInsets.only(bottom: 10),
                child: HairlineCard(
                  accentTopColor:
                      o.needsPacking ? RayvvinColors.saffron : null,
                  padding: const EdgeInsets.all(14),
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
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(width: 8),
                          StatusBadge(
                            status: o.status == 'canceled'
                                ? 'canceled'
                                : o.fulfillmentStatus,
                          ),
                          const SizedBox(width: 6),
                          StatusBadge(status: o.paymentStatus),
                          const Spacer(),
                          Text(
                            formatPence(o.totalPence, o.currencyCode),
                            style: const TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(Icons.person_outline_rounded,
                              size: 15, color: muted),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              o.email.isEmpty ? 'Guest UK Shopper' : o.email,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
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
                          Icon(Icons.location_on_outlined,
                              size: 15, color: muted),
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
                            '${o.itemsCount} item(s)',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: isDark
                                  ? RayvvinColors.mintBright
                                  : RayvvinColors.teal,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(Icons.chevron_right_rounded,
                              size: 18, color: muted),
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
