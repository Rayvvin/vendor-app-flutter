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
  String _statusFilter = 'all'; // all | published | draft | low_stock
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
        'Set a GBP (£) price above £0.00 in the composer before publishing.',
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

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openComposer(),
        backgroundColor: RayvvinColors.pine,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'Add Produce',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          final session = context.read<MerchantSession>();
          await _load();
          await session.refreshBadges();
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 92),
          children: [
            SectionHeading(
              title: 'UK Produce & Pantry Catalogue',
              subtitle:
                  '$liveCount live · $draftCount drafts · Priced in £ GBP',
            ),
            const SizedBox(height: 12),

            // Search bar
            TextField(
              controller: _searchCtrl,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Search by product name, brand, or SKU…',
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

            // Status tabs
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
                    accentColor: RayvvinColors.saffron,
                    onTap: () => setState(() => _statusFilter = 'low_stock'),
                  ),
                ],
              ),
            ),

            // Rayvvin Aisles category pills
            if (_categories.isNotEmpty) ...[
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    ChoiceChip(
                      label: const Text('All Aisles', style: TextStyle(fontSize: 12)),
                      selected: _categoryFilter == 'all',
                      onSelected: (_) => setState(() => _categoryFilter = 'all'),
                    ),
                    ..._categories.map(
                      (c) => Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: ChoiceChip(
                          label: Text(c.name, style: const TextStyle(fontSize: 12)),
                          selected: _categoryFilter == c.id,
                          onSelected: (_) => setState(() => _categoryFilter = c.id),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // Unlinked storefront channel banner
            if (unlinked.isNotEmpty) ...[
              const SizedBox(height: 12),
              HairlineCard(
                accentTopColor: RayvvinColors.saffron,
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    const Icon(Icons.sync_problem_rounded,
                        color: RayvvinColors.saffron, size: 22),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${unlinked.length} live item(s) missing UK sales channel',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            'Sync now so UK shoppers see them in Rayvvin search.',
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
                        padding: const EdgeInsets.symmetric(horizontal: 12),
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
                final primaryVar = p.variants.isNotEmpty ? p.variants.first : null;
                final price = p.primaryPricePence;
                final isBusy = _busyItemId == p.id;
                final isLow = p.variants.any((v) => v.inventoryQuantity <= 5);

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
                              width: 60,
                              height: 60,
                              radius: 10,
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
                                            fontSize: 14.5,
                                            fontWeight: FontWeight.w700,
                                            height: 1.2,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        price != null
                                            ? formatPence(price, p.primaryCurrency)
                                            : 'No £ price',
                                        style: TextStyle(
                                          fontSize: 15,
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
                                  const SizedBox(height: 5),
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
                                          style: TextStyle(fontSize: 11.5, color: muted),
                                        ),
                                      if (p.variants.length > 1)
                                        Text(
                                          '· ${p.variants.length} packs',
                                          style: TextStyle(fontSize: 11.5, color: muted),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        const Divider(height: 1),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            // Inline stock stepper on primary pack
                            if (primaryVar != null) ...[
                              Text(
                                isLow ? 'Low stock:' : 'Stock:',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: isLow ? RayvvinColors.saffron : muted,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: isDark
                                        ? RayvvinColors.darkLine
                                        : RayvvinColors.lightLine,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    InkWell(
                                      onTap: _busyItemId == primaryVar.id
                                          ? null
                                          : () => _stepStock(p, primaryVar, -1),
                                      child: const Padding(
                                        padding: EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 5),
                                        child: Icon(Icons.remove, size: 15),
                                      ),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 6),
                                      child: Text(
                                        '${primaryVar.inventoryQuantity}',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                          color: isLow ? RayvvinColors.saffron : null,
                                        ),
                                      ),
                                    ),
                                    InkWell(
                                      onTap: _busyItemId == primaryVar.id
                                          ? null
                                          : () => _stepStock(p, primaryVar, 1),
                                      child: const Padding(
                                        padding: EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 5),
                                        child: Icon(Icons.add, size: 15),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            const Spacer(),
                            OutlinedButton(
                              onPressed: isBusy ? null : () => _togglePublish(p),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 34),
                                padding: const EdgeInsets.symmetric(horizontal: 10),
                              ),
                              child: Text(
                                p.status == 'published' ? 'Move to Draft' : 'Publish Live',
                                style: const TextStyle(fontSize: 11.5),
                              ),
                            ),
                            const SizedBox(width: 4),
                            PopupMenuButton<String>(
                              icon: Icon(Icons.more_vert_rounded,
                                  size: 19, color: muted),
                              onSelected: (act) {
                                if (act == 'edit') _openComposer(p);
                                if (act == 'archive') _archiveProduct(p);
                              },
                              itemBuilder: (_) => const [
                                PopupMenuItem(
                                  value: 'edit',
                                  child: Text('Edit Details & Packs'),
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
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
        decoration: BoxDecoration(
          color: selected
              ? activeBg
              : (isDark ? RayvvinColors.darkSurface : Colors.white),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected
                ? activeBg
                : (isDark ? RayvvinColors.darkLine : RayvvinColors.lightLine),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: selected
                ? Colors.white
                : (isDark ? RayvvinColors.darkInk : RayvvinColors.pine),
          ),
        ),
      ),
    );
  }
}
