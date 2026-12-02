import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/rayvvin_theme.dart';
import '../core/uk_constants.dart';
import '../models/merchant_models.dart';
import '../services/rayvvin_api.dart';
import '../state/merchant_session.dart';
import '../widgets/studio_widgets.dart';

class OrderWorkbenchScreen extends StatefulWidget {
  const OrderWorkbenchScreen({super.key, required this.orderId});

  final String orderId;

  @override
  State<OrderWorkbenchScreen> createState() => _OrderWorkbenchScreenState();
}

class _OrderWorkbenchScreenState extends State<OrderWorkbenchScreen> {
  final _noteCtrl = TextEditingController();
  final Set<String> _packedItemIds = {};

  bool _loading = true;
  bool _savingNote = false;
  bool _updatingStatus = false;

  OrderRecord? _order;
  List<OrderLineItem> _items = [];
  UkAddressRecord? _address;
  List<FulfillmentRecord> _fulfillments = [];
  List<OrderNoteRecord> _notes = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await RayvvinApi.instance.fetchOrderDetail(widget.orderId);
      if (!mounted) return;
      final items = res['items'] as List<OrderLineItem>;
      final ord = res['order'] as OrderRecord;
      setState(() {
        _order = ord;
        _items = items;
        _address = res['address'] as UkAddressRecord?;
        _fulfillments = res['fulfillments'] as List<FulfillmentRecord>;
        _notes = res['notes'] as List<OrderNoteRecord>;
        if (ord.fulfillmentStatus == 'shipped' ||
            ord.fulfillmentStatus == 'fulfilled') {
          _packedItemIds.addAll(items.map((i) => i.id));
        }
      });
    } catch (e) {
      _toast('Could not load order: $e', error: true);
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

  Future<void> _launchExternal(String uriStr) async {
    final uri = Uri.tryParse(uriStr);
    if (uri == null) return;
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      _toast('Could not open link.', error: true);
    }
  }

  void _openDispatchSheet() {
    final identity = context.read<MerchantSession>().identity;
    if (identity == null || _order == null) return;

    UkCourierOption selectedCourier = kUkCouriers.first;
    final trackCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    bool notifyCustomer = true;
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
                Text(
                  'Pack & Dispatch Order #${_order!.displayId}',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Select a UK courier, local delivery van, or Click & Collect counter pickup.',
                  style: TextStyle(fontSize: 12.5, color: RayvvinColors.lightMutedInk),
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  initialValue: selectedCourier.id,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'UK Courier / Fulfilment Service',
                    prefixIcon: Icon(Icons.local_shipping_outlined, size: 18),
                  ),
                  items: kUkCouriers
                      .map(
                        (c) => DropdownMenuItem(
                          value: c.id,
                          child: Text(
                            c.coldChain ? '${c.label} ❄' : c.label,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (id) {
                    if (id == null) return;
                    setSheet(() {
                      selectedCourier =
                          kUkCouriers.firstWhere((c) => c.id == id);
                    });
                  },
                ),
                const SizedBox(height: 6),
                Text(
                  'ETA: ${selectedCourier.eta}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: RayvvinColors.teal,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: trackCtrl,
                  textCapitalization: TextCapitalization.characters,
                  decoration: InputDecoration(
                    labelText: selectedCourier.mode == 'click_collect'
                        ? 'Pickup Code / Shelf Ref (optional)'
                        : 'Courier Tracking Number',
                    hintText: selectedCourier.mode == 'click_collect'
                        ? 'e.g. COUNTER-B4'
                        : 'e.g. GB123456789RM',
                    prefixIcon: const Icon(Icons.qr_code_2_rounded, size: 18),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: notesCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Note for UK Shopper (optional)',
                    hintText: 'e.g. Packed with insulated ice-pack for chilled greens',
                  ),
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: notifyCustomer,
                  onChanged: (v) => setSheet(() => notifyCustomer = v),
                  title: const Text(
                    'Email tracking notification to shopper',
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    _order!.email,
                    style: const TextStyle(fontSize: 11.5),
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: busy
                      ? null
                      : () async {
                          setSheet(() => busy = true);
                          try {
                            await RayvvinApi.instance.dispatchOrderUk(
                              identity: identity,
                              orderId: _order!.id,
                              courier: selectedCourier,
                              trackingNumber: trackCtrl.text,
                              notes: notesCtrl.text,
                              notifyCustomer: notifyCustomer,
                            );
                            if (ctx.mounted) Navigator.pop(ctx);
                            _toast(
                              'Order #${_order!.displayId} marked dispatched via ${selectedCourier.label}.',
                            );
                            await _load();
                            if (mounted) {
                              await context
                                  .read<MerchantSession>()
                                  .refreshBadges();
                            }
                          } catch (e) {
                            _toast('Dispatch failed: $e', error: true);
                          } finally {
                            if (ctx.mounted) setSheet(() => busy = false);
                          }
                        },
                  icon: busy
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.send_rounded, size: 18),
                  label: Text(
                    busy ? 'Dispatching…' : 'Confirm UK Dispatch',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openEditAddressSheet() {
    final addr = _address;
    if (addr == null) return;

    final firstCtrl = TextEditingController(text: addr.firstName ?? '');
    final lastCtrl = TextEditingController(text: addr.lastName ?? '');
    final line1Ctrl = TextEditingController(text: addr.address1 ?? '');
    final line2Ctrl = TextEditingController(text: addr.address2 ?? '');
    final cityCtrl = TextEditingController(text: addr.city ?? '');
    final countyCtrl = TextEditingController(text: addr.province ?? '');
    final postcodeCtrl = TextEditingController(text: addr.postalCode ?? '');
    final phoneCtrl = TextEditingController(text: addr.phone ?? '');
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
                  'Edit UK Delivery Address',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: firstCtrl,
                        decoration: const InputDecoration(labelText: 'First Name'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: lastCtrl,
                        decoration: const InputDecoration(labelText: 'Last Name'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: line1Ctrl,
                  decoration: const InputDecoration(labelText: 'Address Line 1'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: line2Ctrl,
                  decoration: const InputDecoration(labelText: 'Address Line 2'),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: cityCtrl,
                        decoration: const InputDecoration(labelText: 'UK City'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: postcodeCtrl,
                        textCapitalization: TextCapitalization.characters,
                        decoration: const InputDecoration(labelText: 'Postcode'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: countyCtrl,
                        decoration: const InputDecoration(labelText: 'County'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: phoneCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(labelText: 'UK Phone'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: busy
                      ? null
                      : () async {
                          setSheet(() => busy = true);
                          try {
                            await RayvvinApi.instance.updateOrderAddress(
                              addr.id,
                              firstName: firstCtrl.text,
                              lastName: lastCtrl.text,
                              address1: line1Ctrl.text,
                              address2: line2Ctrl.text,
                              city: cityCtrl.text,
                              province: countyCtrl.text,
                              postalCode: postcodeCtrl.text,
                              phone: phoneCtrl.text,
                            );
                            if (ctx.mounted) Navigator.pop(ctx);
                            _toast('UK delivery address updated.');
                            await _load();
                          } catch (e) {
                            _toast('Could not update address: $e', error: true);
                          } finally {
                            if (ctx.mounted) setSheet(() => busy = false);
                          }
                        },
                  child: Text(busy ? 'Saving…' : 'Save Delivery Address'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _addNote() async {
    final text = _noteCtrl.text.trim();
    if (text.isEmpty || _order == null) return;
    final authorId = context.read<MerchantSession>().identity?.medusaUserId;
    setState(() => _savingNote = true);
    try {
      await RayvvinApi.instance.addOrderNote(_order!.id, text, authorId);
      _noteCtrl.clear();
      _toast('Packing note added.');
      await _load();
    } catch (e) {
      _toast('Could not add note: $e', error: true);
    } finally {
      if (mounted) setState(() => _savingNote = false);
    }
  }

  Future<void> _changeOrderStatus(String nextStatus) async {
    if (_order == null) return;
    if (nextStatus == 'canceled') {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Cancel UK Order?'),
          content: Text(
            'Cancel Order #${_order!.displayId}? This action updates the shopper order record immediately.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Keep Order'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: RayvvinColors.danger),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Cancel Order'),
            ),
          ],
        ),
      );
      if (confirm != true) return;
    }

    setState(() => _updatingStatus = true);
    try {
      await RayvvinApi.instance.updateOrderStatus(_order!.id, nextStatus);
      _toast(
        nextStatus == 'completed'
            ? 'Order #${_order!.displayId} marked completed.'
            : 'Order #${_order!.displayId} cancelled.',
      );
      await _load();
      if (mounted) await context.read<MerchantSession>().refreshBadges();
    } catch (e) {
      _toast('Status update failed: $e', error: true);
    } finally {
      if (mounted) setState(() => _updatingStatus = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? RayvvinColors.darkMutedInk : RayvvinColors.lightMutedInk;
    final ord = _order;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          ord != null ? 'Order #${ord.displayId}' : 'Order Workbench',
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        actions: [
          if (ord != null && ord.status != 'canceled')
            PopupMenuButton<String>(
              onSelected: _changeOrderStatus,
              itemBuilder: (_) => [
                if (ord.status != 'completed')
                  const PopupMenuItem(
                    value: 'completed',
                    child: Text('Mark Order Completed'),
                  ),
                const PopupMenuItem(
                  value: 'canceled',
                  child: Text(
                    'Cancel Order',
                    style: TextStyle(color: RayvvinColors.danger),
                  ),
                ),
              ],
            ),
        ],
      ),
      body: _loading || ord == null
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
                children: [
                  // Top Order Summary & Dispatch Action Card
                  HairlineCard(
                    accentTopColor: ord.needsPacking
                        ? RayvvinColors.saffron
                        : RayvvinColors.teal,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Wrap(
                              spacing: 6,
                              children: [
                                StatusBadge(
                                  status: ord.status == 'canceled'
                                      ? 'canceled'
                                      : ord.fulfillmentStatus,
                                ),
                                StatusBadge(status: ord.paymentStatus),
                                if (ord.status == 'completed')
                                  const StatusBadge(status: 'completed'),
                              ],
                            ),
                            Text(
                              formatUkDate(ord.createdAt, withTime: true),
                              style: TextStyle(fontSize: 11.5, color: muted),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'BASKET TOTAL (GBP)',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 1.0,
                                    color: muted,
                                  ),
                                ),
                                Text(
                                  formatPence(ord.totalPence, ord.currencyCode),
                                  style: const TextStyle(
                                    fontSize: 24,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                            if (ord.status != 'canceled')
                              FilledButton.icon(
                                onPressed: _openDispatchSheet,
                                icon: const Icon(
                                    Icons.local_shipping_outlined,
                                    size: 18),
                                label: Text(
                                  _fulfillments.isEmpty
                                      ? 'Pack & Dispatch'
                                      : 'Log Parcel',
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Interactive Line-Item Packing Checklist
                  HairlineCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Packing Checklist',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              '${_packedItemIds.length}/${_items.length} ticked',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: RayvvinColors.teal,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Tap each produce item as you pack it for dispatch or counter pickup.',
                          style: TextStyle(fontSize: 12, color: muted),
                        ),
                        const SizedBox(height: 10),
                        if (_items.isEmpty)
                          Text(
                            'No line items attached to this order.',
                            style: TextStyle(fontSize: 13, color: muted),
                          )
                        else
                          ..._items.map((item) {
                            final packed = _packedItemIds.contains(item.id);
                            return InkWell(
                              onTap: () => setState(() {
                                if (packed) {
                                  _packedItemIds.remove(item.id);
                                } else {
                                  _packedItemIds.add(item.id);
                                }
                              }),
                              borderRadius: BorderRadius.circular(10),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                child: Row(
                                  children: [
                                    Icon(
                                      packed
                                          ? Icons.check_box_rounded
                                          : Icons.check_box_outline_blank_rounded,
                                      color: packed ? RayvvinColors.teal : muted,
                                      size: 22,
                                    ),
                                    const SizedBox(width: 10),
                                    SafeProduceImage(
                                      url: item.thumbnail,
                                      width: 44,
                                      height: 44,
                                      radius: 8,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            item.title,
                                            style: TextStyle(
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w600,
                                              decoration: packed
                                                  ? TextDecoration.lineThrough
                                                  : null,
                                              color: packed ? muted : null,
                                            ),
                                          ),
                                          Text(
                                            '${formatPence(item.unitPricePence, ord.currencyCode)} × ${item.quantity}',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: muted,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Text(
                                      formatPence(
                                          item.lineTotalPence, ord.currencyCode),
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Shopper & UK Delivery Address Card
                  HairlineCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'UK Shopper & Delivery Address',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (_address != null)
                              TextButton(
                                onPressed: _openEditAddressSheet,
                                child: const Text('Edit', style: TextStyle(fontSize: 12)),
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _address?.recipientName ?? 'UK Shopper',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (_address != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            [
                              _address!.address1,
                              _address!.address2,
                              _address!.city,
                              _address!.province,
                              _address!.postalCode,
                              'United Kingdom',
                            ]
                                .where((s) => s != null && s.trim().isNotEmpty)
                                .join(', '),
                            style: TextStyle(fontSize: 13, color: muted, height: 1.4),
                          ),
                        ],
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            if (ord.email.isNotEmpty)
                              OutlinedButton.icon(
                                onPressed: () =>
                                    _launchExternal('mailto:${ord.email}'),
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(0, 36),
                                  padding: const EdgeInsets.symmetric(horizontal: 12),
                                ),
                                icon: const Icon(Icons.mail_outline, size: 15),
                                label: Text(
                                  ord.email,
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                            if ((_address?.phone ?? '').trim().isNotEmpty)
                              OutlinedButton.icon(
                                onPressed: () =>
                                    _launchExternal('tel:${_address!.phone}'),
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(0, 36),
                                  padding: const EdgeInsets.symmetric(horizontal: 12),
                                ),
                                icon: const Icon(Icons.phone_outlined, size: 15),
                                label: Text(
                                  _address!.phone!,
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Logged UK Dispatches / Tracking
                  HairlineCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'UK Courier & Dispatch Log',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 10),
                        if (_fulfillments.isEmpty)
                          Text(
                            'Not dispatched yet. Tap "Pack & Dispatch" above when the parcel is sealed.',
                            style: TextStyle(fontSize: 12.5, color: muted),
                          )
                        else
                          ..._fulfillments.map(
                            (f) => Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? RayvvinColors.darkCanvas
                                    : RayvvinColors.lightCanvas,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: isDark
                                      ? RayvvinColors.darkLine
                                      : RayvvinColors.lightLine,
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          f.carrier,
                                          style: const TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        formatUkDate(
                                          f.shippedAt ?? f.createdAt,
                                          withTime: true,
                                        ),
                                        style: TextStyle(fontSize: 11, color: muted),
                                      ),
                                    ],
                                  ),
                                  if (f.trackingNumber.isNotEmpty) ...[
                                    const SizedBox(height: 6),
                                    Row(
                                      children: [
                                        const Icon(Icons.qr_code_rounded,
                                            size: 15, color: RayvvinColors.teal),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: SelectableText(
                                            f.trackingNumber,
                                            style: const TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                        if (f.trackingUrl.isNotEmpty)
                                          TextButton.icon(
                                            onPressed: () =>
                                                _launchExternal(f.trackingUrl),
                                            icon: const Icon(
                                                Icons.open_in_new_rounded,
                                                size: 14),
                                            label: const Text('Track',
                                                style: TextStyle(fontSize: 12)),
                                          ),
                                      ],
                                    ),
                                  ],
                                  if ((f.notes ?? '').isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      f.notes!,
                                      style: TextStyle(fontSize: 12, color: muted),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Internal Packing Notes
                  HairlineCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Internal Shop Notes',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _noteCtrl,
                                decoration: const InputDecoration(
                                  hintText: 'Add a packing or cold-pack note…',
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            FilledButton(
                              onPressed: _savingNote ? null : _addNote,
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(0, 48),
                                padding: const EdgeInsets.symmetric(horizontal: 14),
                              ),
                              child: Text(_savingNote ? '…' : 'Add'),
                            ),
                          ],
                        ),
                        if (_notes.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          ..._notes.map(
                            (n) => Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Icon(Icons.sticky_note_2_outlined,
                                      size: 16, color: RayvvinColors.teal),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(n.value,
                                            style: const TextStyle(fontSize: 13)),
                                        Text(
                                          formatUkDate(n.createdAt, withTime: true),
                                          style: TextStyle(
                                              fontSize: 10.5, color: muted),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  if (ord.status != 'completed' && ord.status != 'canceled') ...[
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      onPressed: _updatingStatus
                          ? null
                          : () => _changeOrderStatus('completed'),
                      icon: const Icon(Icons.task_alt_rounded, size: 18),
                      label: const Text('Mark Order Completed'),
                    ),
                  ],
                ],
              ),
            ),
    );
  }
}
