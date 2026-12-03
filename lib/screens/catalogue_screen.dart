import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/rayvvin_theme.dart';
import '../core/uk_constants.dart';
import '../models/merchant_models.dart';
import '../services/rayvvin_api.dart';
import '../state/merchant_session.dart';
import '../widgets/studio_widgets.dart';
import 'product_composer_screen.dart';

class CatalogueScreen extends StatefulWidget {
  const CatalogueScreen({super.key});

  @override
  State<CatalogueScreen> createState() => _CatalogueScreenState();
}

class _CatalogueScreenState extends State<CatalogueScreen> {
  final _searchCtrl = TextEditingController();

  bool _loading = true;
  bool _syncingChannels = false;
  String? _busyItemId;
  String? _expandedStockId;
  String _statusFilter = 'all';
  String _categoryFilter = 'all';

  List<ProductRecord> _products = [];
  List<CategoryRecord> _categories = [];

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
      final results = await Future.wait([
        RayvvinApi.instance.fetchShopProducts(storeId),
        RayvvinApi.instance.fetchCategories(),
      ]);
      if (!mounted) return;
      setState(() {
        _products = results[0] as List<ProductRecord>;
        _categories = results[1] as List<CategoryRecord>;
      });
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

  Future<void> _stepStock(ProductRecord p, VariantRecord v, int delta) async {
    final next = (v.inventoryQuantity + delta).clamp(0, 99999);
    if (next == v.inventoryQuantity) return;
    setState(() {
      _busyItemId = v.id;
      v.inventoryQuantity = next;
    });
    try {
      await RayvvinApi.instance.updateVariantStock(v.id, next);
      if (mounted) await context.read<MerchantSession>().refreshBadges();
    } catch (e) {
      _toast('Could not update stock: $e', error: true);
      await _load();
    } finally {
      if (mounted) setState(() => _busyItemId = null);
    }
  }

  Future<void> _togglePublish(ProductRecord p) async {
    final nextStatus = p.status == 'published' ? 'draft' : 'published';
    if (nextStatus == 'published' && (p.primaryPricePence ?? 0) <= 0) {
      _toast(
        'Set a GBP (£) price above £0.00 before publishing live.',
        error: true,
      );
      return;
    }
    final storeId = context.read<MerchantSession>().identity?.storeId;
    setState(() => _busyItemId = p.id);
    try {
      await RayvvinApi.instance.toggleProductStatus(p.id, nextStatus, storeId);
      _toast(
        nextStatus == 'published'
            ? '"${p.title}" is now live on Rayvvin UK.'
            : '"${p.title}" moved to drafts.',
      );
      await _load();
      if (mounted) await context.read<MerchantSession>().refreshBadges();
    } catch (e) {
      _toast('Could not update status: $e', error: true);
    } finally {
      if (mounted) setState(() => _busyItemId = null);
    }
  }

  Future<void> _archiveProduct(ProductRecord p) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Archive Produce Item?'),
        content: Text(
          'Remove "${p.title}" from your live Rayvvin UK storefront? Existing orders remain intact.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: RayvvinColors.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Archive'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    setState(() => _busyItemId = p.id);
    try {
      await RayvvinApi.instance.archiveProduct(p.id);
      _toast('Archived "${p.title}".');
      await _load();
      if (mounted) await context.read<MerchantSession>().refreshBadges();
    } catch (e) {
      _toast('Archive failed: $e', error: true);
    } finally {
      if (mounted) setState(() => _busyItemId = null);
    }
  }

  Future<void> _syncChannels(List<ProductRecord> unlinked) async {
    final storeId = context.read<MerchantSession>().identity?.storeId;
    if (storeId == null || unlinked.isEmpty) return;
    setState(() => _syncingChannels = true);
    try {
      await RayvvinApi.instance.syncUnlinkedProducts(
        unlinked.map((p) => p.id).toList(),
        storeId,
      );
      _toast('Synced ${unlinked.length} item(s) to the Rayvvin UK storefront.');
      await _load();
    } catch (e) {
      _toast('Sync failed: $e', error: true);
    } finally {
      if (mounted) setState(() => _syncingChannels = false);
    }
  }

  Future<void> _openComposer([ProductRecord? existing]) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => ProductComposerScreen(existing: existing),
      ),
    );
    if (changed == true) {
      await _load();
      if (mounted) await context.read<MerchantSession>().refreshBadges();
    }
  }

  void _openAislePicker() {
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
              'Filter by Rayvvin Aisle',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('All Aisles'),
                  selected: _categoryFilter == 'all',
                  onSelected: (_) {
                    setState(() => _categoryFilter = 'all');
                    Navigator.pop(ctx);
                  },
                ),
                ..._categories.map(
                  (c) => ChoiceChip(
                    label: Text(c.name),
                    selected: _categoryFilter == c.id,
                    onSelected: (_) {
                      setState(() => _categoryFilter = c.id);
                      Navigator.pop(ctx);
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  List<ProductRecord> get _filtered {
    final q = _searchCtrl.text.trim().toLowerCase();
    return _products.where((p) {
      if (_statusFilter == 'published' && p.status != 'published') return false;
      if (_statusFilter == 'draft' && p.status == 'published') return false;
      if (_statusFilter == 'low_stock' &&
          !p.variants.any((v) => v.inventoryQuantity <= 5)) {
        return false;
      }
      if (_categoryFilter != 'all' &&
          !p.categories.any((c) => c.id == _categoryFilter)) {
        return false;
      }
      if (q.isNotEmpty) {
        final inTitle = p.title.toLowerCase().contains(q);
        final inSub = (p.subtitle ?? '').toLowerCase().contains(q);
        final inSku =
            p.variants.any((v) => (v.sku ?? '').toLowerCase().contains(q));
        final inBrand = p.brand.toLowerCase().contains(q);
        if (!inTitle && !inSub && !inSku && !inBrand) return false;
      }
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? RayvvinColors.darkMutedInk : RayvvinColors.lightMutedInk;

    final unlinked = _products
        .where((p) => p.status == 'published' && !p.hasSalesChannel)
        .toList();
    final liveCount = _products.where((p) => p.status == 'published').length;
    final draftCount = _products.length - liveCount;
    final lowCount = _products
        .where((p) => p.variants.any((v) => v.inventoryQuantity <= 5))
        .length;
    final visible = _filtered;

    final activeAisleName = _categoryFilter == 'all'
        ? null
        : _categories.where((c) => c.id == _categoryFilter).firstOrNull?.name;

    return RefreshIndicator(
      onRefresh: () async {
        final session = context.read<MerchantSession>();
        await _load();
        await session.refreshBadges();
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
        children: [
          // Header with crisp inline "+ Add" CTA (no floating FAB blocking cards!)
          SectionHeading(
            title: 'Produce & Pantry',
            subtitle: '$liveCount live · $draftCount drafts · £ GBP',
            trailing: FilledButton.icon(
              onPressed: () => _openComposer(),
              style: FilledButton.styleFrom(
                backgroundColor: RayvvinColors.terracotta,
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 40),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text(
                'Add',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Rounded search + sleek Aisle Filter button side by side
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Search yams, garri, SKU…',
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
                      borderSide:
                          BorderSide(color: Theme.of(context).dividerColor),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(999),
                      borderSide:
                          BorderSide(color: Theme.of(context).dividerColor),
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
              ),
              if (_categories.isNotEmpty) ...[
                const SizedBox(width: 8),
                InkWell(
                  onTap: _openAislePicker,
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    height: 46,
                    padding: const EdgeInsets.symmetric(horizontal: 13),
                    decoration: BoxDecoration(
                      color: activeAisleName != null
                          ? RayvvinColors.pine
                          : (isDark
                              ? RayvvinColors.darkSurface
                              : RayvvinColors.lightSurface),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: activeAisleName != null
                            ? RayvvinColors.pine
                            : Theme.of(context).dividerColor,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.tune_rounded,
                          size: 17,
                          color: activeAisleName != null
                              ? Colors.white
                              : (isDark
                                  ? RayvvinColors.darkInk
                                  : RayvvinColors.pine),
                        ),
                        if (activeAisleName != null) ...[
                          const SizedBox(width: 6),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 80),
                            child: Text(
                              activeAisleName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),

          // Single clean row of status pills
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _FilterPill(
                  label: 'All (${_products.length})',
                  selected: _statusFilter == 'all',
                  onTap: () => setState(() => _statusFilter = 'all'),
                ),
                const SizedBox(width: 8),
                _FilterPill(
                  label: 'Live ($liveCount)',
                  selected: _statusFilter == 'published',
                  onTap: () => setState(() => _statusFilter = 'published'),
                ),
                const SizedBox(width: 8),
                _FilterPill(
                  label: 'Drafts ($draftCount)',
                  selected: _statusFilter == 'draft',
                  onTap: () => setState(() => _statusFilter = 'draft'),
                ),
                const SizedBox(width: 8),
                _FilterPill(
                  label: 'Low Stock ($lowCount)',
                  selected: _statusFilter == 'low_stock',
                  accentColor: RayvvinColors.terracotta,
                  onTap: () => setState(() => _statusFilter = 'low_stock'),
                ),
              ],
            ),
          ),

          // Unlinked storefront channel banner
          if (unlinked.isNotEmpty) ...[
            const SizedBox(height: 12),
            HairlineCard(
              accentTopColor: RayvvinColors.terracotta,
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  const Icon(
                    Icons.sync_problem_rounded,
                    color: RayvvinColors.terracotta,
                    size: 22,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${unlinked.length} live item(s) need storefront sync',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'Publish to UK Rayvvin search now.',
                          style: TextStyle(fontSize: 11.5, color: muted),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _syncingChannels
                        ? null
                        : () => _syncChannels(unlinked),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 36),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    child: Text(_syncingChannels ? 'Syncing…' : 'Sync'),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 14),

          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 56),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (visible.isEmpty)
            EmptyStateCard(
              icon: Icons.inventory_2_outlined,
              title: _products.isEmpty
                  ? 'No produce listed yet'
                  : 'No items match your filters',
              description: _products.isEmpty
                  ? 'Add fresh yams, plantains, swallow flours, meats, or drinks priced in £ GBP.'
                  : 'Clear your search query or switch aisle filters to see more listings.',
              action: _products.isEmpty
                  ? FilledButton.icon(
                      onPressed: () => _openComposer(),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Add First Item (£)'),
                    )
                  : OutlinedButton(
                      onPressed: () {
                        _searchCtrl.clear();
                        setState(() {
                          _statusFilter = 'all';
                          _categoryFilter = 'all';
                        });
                      },
                      child: const Text('Reset Filters'),
                    ),
            )
          else
            ...visible.map((p) {
              final price = p.primaryPricePence;
              final isBusy = _busyItemId == p.id;
              final isLow = p.variants.any((v) => v.inventoryQuantity <= 5);
              final isLive = p.status == 'published';
              final isExpanded =
                  _expandedStockId == p.id && p.variants.length > 1;

              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: HairlineCard(
                  onTap: () => _openComposer(p),
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SafeProduceImage(
                            url: p.thumbnail,
                            width: 64,
                            height: 64,
                            radius: 14,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        p.title,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w800,
                                          height: 1.2,
                                          letterSpacing: -0.2,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      price != null
                                          ? formatPence(
                                              price,
                                              p.primaryCurrency,
                                            )
                                          : 'Unpriced',
                                      style: TextStyle(
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w800,
                                        color: price != null
                                            ? (isDark
                                                ? RayvvinColors.mintBright
                                                : RayvvinColors.pine)
                                            : RayvvinColors.danger,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    StatusBadge(status: p.status),
                                    if (p.storageType != 'ambient')
                                      StatusBadge(status: p.storageType),
                                    if (p.categories.isNotEmpty)
                                      Text(
                                        p.categories.first.name,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: muted,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Clean unified inventory bar (same height & style for 1-pack and multi-pack!)
                      Row(
                        children: [
                          if (p.variants.length == 1)
                            _CompactStepper(
                              qty: p.variants.first.inventoryQuantity,
                              isLow: isLow,
                              busy: _busyItemId == p.variants.first.id,
                              onDecrement: () =>
                                  _stepStock(p, p.variants.first, -1),
                              onIncrement: () =>
                                  _stepStock(p, p.variants.first, 1),
                            )
                          else if (p.variants.length > 1)
                            InkWell(
                              onTap: () => setState(() {
                                _expandedStockId = isExpanded ? null : p.id;
                              }),
                              borderRadius: BorderRadius.circular(999),
                              child: Container(
                                height: 34,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? RayvvinColors.darkSubtle
                                      : RayvvinColors.lightSubtle,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      '${p.totalStock}',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                        color: isLow
                                            ? RayvvinColors.terracotta
                                            : null,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      '· ${p.variants.length} packs',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: muted,
                                      ),
                                    ),
                                    const SizedBox(width: 3),
                                    Icon(
                                      isExpanded
                                          ? Icons.keyboard_arrow_up_rounded
                                          : Icons.keyboard_arrow_down_rounded,
                                      size: 16,
                                      color: muted,
                                    ),
                                  ],
                                ),
                              ),
                            )
                          else
                            Text(
                              'Tap to add pack',
                              style: TextStyle(fontSize: 12, color: muted),
                            ),

                          const Spacer(),

                          // Sleek compact Live Switch instead of clunky "Move to Draft" box
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                isLive ? 'Live' : 'Draft',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: isLive ? RayvvinColors.teal : muted,
                                ),
                              ),
                              const SizedBox(width: 2),
                              Transform.scale(
                                scale: 0.82,
                                child: Switch.adaptive(
                                  value: isLive,
                                  activeThumbColor: Colors.white,
                                  activeTrackColor: RayvvinColors.teal,
                                  onChanged: isBusy
                                      ? null
                                      : (_) => _togglePublish(p),
                                ),
                              ),
                            ],
                          ),

                          PopupMenuButton<String>(
                            icon: Icon(
                              Icons.more_horiz_rounded,
                              size: 20,
                              color: muted,
                            ),
                            padding: EdgeInsets.zero,
                            onSelected: (act) {
                              if (act == 'edit') _openComposer(p);
                              if (act == 'archive') _archiveProduct(p);
                            },
                            itemBuilder: (_) => const [
                              PopupMenuItem(
                                value: 'edit',
                                child: Text('Edit Produce & Packs'),
                              ),
                              PopupMenuItem(
                                value: 'archive',
                                child: Text(
                                  'Archive Listing',
                                  style: TextStyle(color: RayvvinColors.danger),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),

                      // Expandable per-pack stock controls for multi-variant produce
                      if (isExpanded) ...[
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: isDark
                                ? RayvvinColors.darkCanvas
                                : RayvvinColors.lightCanvas,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Column(
                            children: p.variants.map((v) {
                              final vLow = v.inventoryQuantity <= 5;
                              return Padding(
                                padding: const EdgeInsets.symmetric(vertical: 4),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        v.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    _CompactStepper(
                                      qty: v.inventoryQuantity,
                                      isLow: vLow,
                                      busy: _busyItemId == v.id,
                                      onDecrement: () => _stepStock(p, v, -1),
                                      onIncrement: () => _stepStock(p, v, 1),
                                    ),
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ],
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

class _CompactStepper extends StatelessWidget {
  const _CompactStepper({
    required this.qty,
    required this.isLow,
    required this.busy,
    required this.onDecrement,
    required this.onIncrement,
  });

  final int qty;
  final bool isLow;
  final bool busy;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      height: 34,
      decoration: BoxDecoration(
        color: isDark ? RayvvinColors.darkSubtle : RayvvinColors.lightSubtle,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: busy ? null : onDecrement,
            borderRadius: BorderRadius.circular(999),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              child: Icon(Icons.remove_rounded, size: 16),
            ),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 32),
            child: Text(
              '$qty',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: isLow ? RayvvinColors.terracotta : null,
              ),
            ),
          ),
          InkWell(
            onTap: busy ? null : onIncrement,
            borderRadius: BorderRadius.circular(999),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              child: Icon(Icons.add_rounded, size: 16),
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
    this.accentColor,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color? accentColor;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeBg = accentColor ?? RayvvinColors.pine;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? activeBg
              : (isDark
                  ? RayvvinColors.darkSurface
                  : RayvvinColors.lightSurface),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected
                ? activeBg
                : Theme.of(context).dividerColor,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: selected
                ? Colors.white
                : (isDark ? RayvvinColors.darkInk : RayvvinColors.pine),
          ),
        ),
      ),
    );
  }
}
