import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/rayvvin_theme.dart';
import '../core/uk_constants.dart';
import '../models/merchant_models.dart';
import '../services/rayvvin_api.dart';
import '../state/merchant_session.dart';
import '../widgets/studio_widgets.dart';
import 'order_workbench_screen.dart';

class DispatchHubScreen extends StatefulWidget {
  const DispatchHubScreen({super.key});

  @override
  State<DispatchHubScreen> createState() => _DispatchHubScreenState();
}

class _DispatchHubScreenState extends State<DispatchHubScreen> {
  bool _loadingShipments = true;
  bool _savingRules = false;
  List<FulfillmentRecord> _shipments = [];

  final Set<String> _modes = {};
  final _vanPostcodesCtrl = TextEditingController();
  final _freeThresholdCtrl = TextEditingController();
  final _collectLeadCtrl = TextEditingController();
  final _collectNoteCtrl = TextEditingController();
  final _coldChainNoteCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _hydrateRules();
    _loadShipments();
  }

  void _hydrateRules() {
    final shop = context.read<MerchantSession>().identity?.shop;
    if (shop == null) return;
    _modes.addAll(shop.deliveryModes);
    final meta = shop.metadata;
    _vanPostcodesCtrl.text = extractSafeString(meta['local_van_postcodes']);
    _freeThresholdCtrl.text =
        extractSafeString(meta['free_delivery_threshold_gbp']);
    _collectLeadCtrl.text =
        extractSafeString(meta['click_collect_lead_time']).isEmpty
            ? 'Ready within 2 hours'
            : extractSafeString(meta['click_collect_lead_time']);
    _collectNoteCtrl.text = extractSafeString(meta['click_collect_instructions']);
    _coldChainNoteCtrl.text = extractSafeString(meta['cold_chain_note']);
  }

  Future<void> _loadShipments() async {
    final storeId = context.read<MerchantSession>().identity?.storeId;
    if (storeId == null || storeId.isEmpty) {
      setState(() => _loadingShipments = false);
      return;
    }
    setState(() => _loadingShipments = true);
    try {
      final rows = await RayvvinApi.instance.fetchShopShipments(storeId);
      if (!mounted) return;
      setState(() => _shipments = rows);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingShipments = false);
    }
  }

  @override
  void dispose() {
    _vanPostcodesCtrl.dispose();
    _freeThresholdCtrl.dispose();
    _collectLeadCtrl.dispose();
    _collectNoteCtrl.dispose();
    _coldChainNoteCtrl.dispose();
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

  Future<void> _saveRules() async {
    final session = context.read<MerchantSession>();
    final shop = session.identity?.shop;
    if (shop == null) return;
    if (_modes.isEmpty) {
      _toast('Select at least one UK fulfilment option.', error: true);
      return;
    }
    setState(() => _savingRules = true);
    try {
      final nextMeta = Map<String, dynamic>.from(shop.metadata)
        ..['delivery_modes'] = _modes.toList()
        ..['local_van_postcodes'] = _vanPostcodesCtrl.text.trim().toUpperCase()
        ..['free_delivery_threshold_gbp'] = _freeThresholdCtrl.text.trim()
        ..['click_collect_lead_time'] = _collectLeadCtrl.text.trim()
        ..['click_collect_instructions'] = _collectNoteCtrl.text.trim()
        ..['cold_chain_note'] = _coldChainNoteCtrl.text.trim();

      await RayvvinApi.instance.updateShopProfile(
        shop.id,
        name: shop.name,
        metadata: nextMeta,
      );
      await session.refreshIdentity();
      _toast('UK delivery & Click-and-Collect rules saved.');
    } catch (e) {
      _toast('Could not save rules: $e', error: true);
    } finally {
      if (mounted) setState(() => _savingRules = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? RayvvinColors.darkMutedInk : RayvvinColors.lightMutedInk;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text(
            'UK Dispatch & Collect Hub',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          bottom: TabBar(
            indicatorColor: isDark ? RayvvinColors.mintBright : RayvvinColors.pine,
            labelColor: isDark ? RayvvinColors.mintBright : RayvvinColors.pine,
            unselectedLabelColor: muted,
            labelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            tabs: const [
              Tab(text: 'Shipments Board'),
              Tab(text: 'Delivery & Collect Rules'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            // Tab 1: Outgoing Shipments Board
            RefreshIndicator(
              onRefresh: _loadShipments,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                children: [
                  SectionHeading(
                    title: 'Outgoing UK Parcels',
                    subtitle: '${_shipments.length} logged dispatches',
                  ),
                  const SizedBox(height: 12),
                  if (_loadingShipments)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 48),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_shipments.isEmpty)
                    const EmptyStateCard(
                      icon: Icons.local_shipping_outlined,
                      title: 'No dispatches logged yet',
                      description:
                          'Dispatched Royal Mail, DPD, Evri, Parcelforce, local van, and Click & Collect orders appear here.',
                    )
                  else
                    ..._shipments.map(
                      (s) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: HairlineCard(
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  OrderWorkbenchScreen(orderId: s.orderId),
                            ),
                          ),
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    s.orderDisplayId != null
                                        ? 'Order #${s.orderDisplayId}'
                                        : 'Shipment',
                                    style: const TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  StatusBadge(status: 'shipped'),
                                  const Spacer(),
                                  Text(
                                    formatUkDate(s.shippedAt ?? s.createdAt),
                                    style: TextStyle(fontSize: 11.5, color: muted),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                s.carrier,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (s.orderEmail != null &&
                                  s.orderEmail!.isNotEmpty)
                                Text(
                                  s.orderEmail!,
                                  style: TextStyle(fontSize: 12, color: muted),
                                ),
                              if (s.trackingNumber.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    const Icon(Icons.qr_code_rounded,
                                        size: 15, color: RayvvinColors.teal),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        s.trackingNumber,
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    if (s.trackingUrl.isNotEmpty)
                                      TextButton.icon(
                                        onPressed: () {
                                          final uri =
                                              Uri.tryParse(s.trackingUrl);
                                          if (uri != null) {
                                            launchUrl(
                                              uri,
                                              mode: LaunchMode
                                                  .externalApplication,
                                            );
                                          }
                                        },
                                        icon: const Icon(
                                            Icons.open_in_new_rounded,
                                            size: 14),
                                        label: const Text('Track'),
                                      ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),

            // Tab 2: UK Delivery & Collect Rules
            ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
              children: [
                HairlineCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Enabled UK Fulfilment Modes',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      ...kUkDeliveryModes.entries.map(
                        (e) => CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          value: _modes.contains(e.key),
                          onChanged: (val) => setState(() {
                            if (val == true) {
                              _modes.add(e.key);
                            } else {
                              _modes.remove(e.key);
                            }
                          }),
                          title: Text(
                            e.value['label']!,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: Text(
                            e.value['desc']!,
                            style: TextStyle(fontSize: 12, color: muted),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                HairlineCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Local Van, Cold-Chain & Click-and-Collect',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _vanPostcodesCtrl,
                        textCapitalization: TextCapitalization.characters,
                        decoration: const InputDecoration(
                          labelText: 'Local Same-Day Van Postcodes',
                          hintText: 'e.g. SE15, SE5, SE22, SW9, E14',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _freeThresholdCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Free UK Delivery Basket Threshold (£ GBP)',
                          prefixText: '£ ',
                          hintText: '60.00',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _collectLeadCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Click & Collect Prep Window',
                          hintText: 'e.g. Ready within 2 hours',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _collectNoteCtrl,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'In-Store Collection Instructions',
                          hintText: 'Ask at main till with your Rayvvin #order number',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _coldChainNoteCtrl,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Chilled / Frozen Packaging Policy',
                          hintText: 'Chilled items dispatch Mon–Thu with insulated gel packs',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                FilledButton.icon(
                  onPressed: _savingRules ? null : _saveRules,
                  icon: const Icon(Icons.check_rounded, size: 18),
                  label: Text(
                    _savingRules ? 'Saving…' : 'Save UK Delivery Rules',
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
