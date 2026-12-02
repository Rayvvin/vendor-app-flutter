import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../core/rayvvin_theme.dart';
import '../core/uk_constants.dart';
import '../models/merchant_models.dart';
import '../services/rayvvin_api.dart';
import '../state/merchant_session.dart';
import '../widgets/studio_widgets.dart';

class _EditablePack {
  _EditablePack({
    required this.id,
    required this.isNew,
    this.priceId,
    required String title,
    required String priceGbp,
    required String stock,
    required String sku,
    this.allowBackorder = false,
  })  : titleCtrl = TextEditingController(text: title),
        priceCtrl = TextEditingController(text: priceGbp),
        stockCtrl = TextEditingController(text: stock),
        skuCtrl = TextEditingController(text: sku);

  final String id;
  final bool isNew;
  final String? priceId;
  final TextEditingController titleCtrl;
  final TextEditingController priceCtrl;
  final TextEditingController stockCtrl;
  final TextEditingController skuCtrl;
  bool allowBackorder;

  void dispose() {
    titleCtrl.dispose();
    priceCtrl.dispose();
    stockCtrl.dispose();
    skuCtrl.dispose();
  }
}

class ProductComposerScreen extends StatefulWidget {
  const ProductComposerScreen({super.key, this.existing});

  final ProductRecord? existing;

  @override
  State<ProductComposerScreen> createState() => _ProductComposerScreenState();
}

class _ProductComposerScreenState extends State<ProductComposerScreen> {
  final _titleCtrl = TextEditingController();
  final _subtitleCtrl = TextEditingController();
  final _packSizeCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _weightCtrl = TextEditingController();
  final _brandCtrl = TextEditingController();
  final _allergensCtrl = TextEditingController();
  final _shelfLifeCtrl = TextEditingController();
  final _imageUrlCtrl = TextEditingController();

  final ImagePicker _picker = ImagePicker();

  bool _saving = false;
  bool _uploadingImg = false;
  String _storageType = 'ambient'; // ambient | chilled | frozen
  String _originCountry = 'NG';
  String? _coverUrl;
  final List<String> _galleryUrls = [];
  final Set<String> _selectedCategoryIds = {};
  final Set<String> _selectedDietaryTags = {};
  final List<_EditablePack> _packs = [];
  final List<String> _removedVariantIds = [];
  List<CategoryRecord> _categories = [];

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    _hydrate();
    _loadExtras();
  }

  void _hydrate() {
    final p = widget.existing;
    if (p == null) {
      _packs.add(
        _EditablePack(
          id: generateMedusaId('variant'),
          isNew: true,
          title: 'Standard Pack',
          priceGbp: '',
          stock: '20',
          sku: '',
        ),
      );
      return;
    }

    _titleCtrl.text = p.title;
    _subtitleCtrl.text = p.subtitle ?? '';
    _packSizeCtrl.text = p.packSize;
    _descCtrl.text = p.description ?? '';
    _weightCtrl.text = p.weightGrams?.toString() ?? '';
    _brandCtrl.text = p.brand;
    _allergensCtrl.text = p.allergens;
    _shelfLifeCtrl.text = p.shelfLife;
    _storageType = p.storageType;
    _originCountry = (p.originCountry != null &&
            kOriginCountries.containsKey(p.originCountry!.toUpperCase()))
        ? p.originCountry!.toUpperCase()
        : 'NG';
    _coverUrl = p.thumbnail;
    if (p.thumbnail != null && p.thumbnail!.trim().isNotEmpty) {
      _galleryUrls.add(p.thumbnail!.trim());
    }
    _selectedCategoryIds.addAll(p.categories.map((c) => c.id));
    _selectedDietaryTags.addAll(p.dietaryTags);

    if (p.variants.isEmpty) {
      _packs.add(
        _EditablePack(
          id: generateMedusaId('variant'),
          isNew: true,
          title: 'Standard Pack',
          priceGbp: '',
          stock: '15',
          sku: '',
        ),
      );
    } else {
      for (final v in p.variants) {
        _packs.add(
          _EditablePack(
            id: v.id,
            isNew: false,
            priceId: v.priceId,
            title: v.title,
            priceGbp: v.pricePence > 0
                ? (v.pricePence / 100.0).toStringAsFixed(2)
                : '',
            stock: v.inventoryQuantity.toString(),
            sku: v.sku ?? '',
            allowBackorder: v.allowBackorder,
          ),
        );
      }
    }
  }

  Future<void> _loadExtras() async {
    try {
      final cats = await RayvvinApi.instance.fetchCategories();
      List<String> gallery = [];
      if (widget.existing != null) {
        gallery = await RayvvinApi.instance.fetchProductGallery(widget.existing!.id);
      }
      if (!mounted) return;
      setState(() {
        _categories = cats;
        for (final url in gallery) {
          if (!_galleryUrls.contains(url)) _galleryUrls.add(url);
        }
        if ((_coverUrl == null || _coverUrl!.isEmpty) && _galleryUrls.isNotEmpty) {
          _coverUrl = _galleryUrls.first;
        }
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _subtitleCtrl.dispose();
    _packSizeCtrl.dispose();
    _descCtrl.dispose();
    _weightCtrl.dispose();
    _brandCtrl.dispose();
    _allergensCtrl.dispose();
    _shelfLifeCtrl.dispose();
    _imageUrlCtrl.dispose();
    for (final p in _packs) {
      p.dispose();
    }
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

  Future<void> _pickAndUploadPhoto(ImageSource source) async {
    try {
      final file = await _picker.pickImage(
        source: source,
        maxWidth: 1600,
        imageQuality: 84,
      );
      if (file == null) return;
      setState(() => _uploadingImg = true);
      final bytes = await file.readAsBytes();
      final url = await RayvvinApi.instance.uploadImageBytes(
        bytes,
        file.name,
        folder: 'products',
      );
      if (!mounted) return;
      setState(() {
        if (!_galleryUrls.contains(url)) _galleryUrls.add(url);
        _coverUrl ??= url;
      });
      _toast('Photo uploaded to Rayvvin storage.');
    } catch (e) {
      _toast('Upload failed: $e', error: true);
    } finally {
      if (mounted) setState(() => _uploadingImg = false);
    }
  }

  void _addImageByUrl() {
    final url = _imageUrlCtrl.text.trim();
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      _toast('Enter a valid https:// image URL.', error: true);
      return;
    }
    setState(() {
      if (!_galleryUrls.contains(url)) _galleryUrls.add(url);
      _coverUrl ??= url;
      _imageUrlCtrl.clear();
    });
  }

  void _addPackOption() {
    setState(() {
      _packs.add(
        _EditablePack(
          id: generateMedusaId('variant'),
          isNew: true,
          title: 'Family Pack (${_packs.length + 1})',
          priceGbp: '',
          stock: '15',
          sku: '',
        ),
      );
    });
  }

  void _removePackOption(int index) {
    if (_packs.length <= 1) {
      _toast('Keep at least one pack option.', error: true);
      return;
    }
    final removed = _packs.removeAt(index);
    if (!removed.isNew) _removedVariantIds.add(removed.id);
    removed.dispose();
    setState(() {});
  }

  double get _previewFirstPrice {
    for (final p in _packs) {
      final v = double.tryParse(p.priceCtrl.text.trim());
      if (v != null && v > 0) return v;
    }
    return 0;
  }

  Future<void> _save(String status) async {
    final storeId = context.read<MerchantSession>().identity?.storeId;
    if (storeId == null || storeId.isEmpty) {
      _toast('No UK shop linked to your account.', error: true);
      return;
    }
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) {
      _toast('Enter a produce or item name.', error: true);
      return;
    }

    final builtVariants = <VariantRecord>[];
    for (final p in _packs) {
      final gbpVal = double.tryParse(p.priceCtrl.text.trim()) ?? 0;
      final pence = (gbpVal * 100).round();
      if (status == 'published' && pence <= 0) {
        _toast(
          'Enter a valid GBP (£) price above £0.00 for "${p.titleCtrl.text.trim().isEmpty ? 'Standard Pack' : p.titleCtrl.text.trim()}".',
          error: true,
        );
        return;
      }
      builtVariants.add(
        VariantRecord(
          id: p.id,
          isNew: p.isNew,
          priceId: p.priceId,
          title: p.titleCtrl.text.trim().isEmpty
              ? 'Standard Pack'
              : p.titleCtrl.text.trim(),
          sku: p.skuCtrl.text.trim(),
          inventoryQuantity: int.tryParse(p.stockCtrl.text.trim()) ?? 0,
          allowBackorder: p.allowBackorder,
          pricePence: pence < 0 ? 0 : pence,
          currencyCode: 'gbp',
        ),
      );
    }

    setState(() => _saving = true);
    try {
      final existingMeta = widget.existing?.metadata ?? <String, dynamic>{};
      final nextMeta = <String, dynamic>{
        ...existingMeta,
        'storage_type': _storageType,
        'pack_size': _packSizeCtrl.text.trim(),
        'brand': _brandCtrl.text.trim(),
        'allergens': _allergensCtrl.text.trim(),
        'shelf_life': _shelfLifeCtrl.text.trim(),
        'dietary_tags': _selectedDietaryTags.toList(),
        'currency': 'gbp',
      };

      await RayvvinApi.instance.saveProduct(
        existingId: widget.existing?.id,
        storeId: storeId,
        title: title,
        subtitle: _subtitleCtrl.text.trim(),
        description: _descCtrl.text.trim(),
        status: status,
        originCountry: _originCountry,
        weightGrams: int.tryParse(_weightCtrl.text.trim()),
        thumbnail: _coverUrl,
        galleryUrls: _galleryUrls,
        categoryIds: _selectedCategoryIds.toList(),
        metadata: nextMeta,
        variants: builtVariants,
        removedVariantIds: _removedVariantIds,
      );

      if (!mounted) return;
      _toast(
        status == 'published'
            ? '"$title" published live in £ GBP!'
            : '"$title" saved as draft.',
      );
      Navigator.pop(context, true);
    } catch (e) {
      _toast('Could not save listing: $e', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? RayvvinColors.darkMutedInk : RayvvinColors.lightMutedInk;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _isEditing ? 'Edit Produce Listing' : 'New UK Produce Listing',
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          decoration: BoxDecoration(
            color: isDark ? RayvvinColors.darkSurface : Colors.white,
            border: Border(
              top: BorderSide(
                color: isDark ? RayvvinColors.darkLine : RayvvinColors.lightLine,
              ),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _saving ? null : () => _save('draft'),
                  child: const Text('Save Draft'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: FilledButton.icon(
                  onPressed: _saving ? null : () => _save('published'),
                  icon: _saving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.publish_rounded, size: 18),
                  label: Text(
                    _saving
                        ? 'Saving…'
                        : (_isEditing ? 'Update Live (£)' : 'Publish Live (£)'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
        children: [
          // Live UK Storefront Card Preview
          HairlineCard(
            accentTopColor: RayvvinColors.teal,
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'LIVE RAYVVIN UK CARD PREVIEW',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.1,
                    color: isDark ? RayvvinColors.mintBright : RayvvinColors.teal,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    SafeProduceImage(
                      url: _coverUrl,
                      width: 64,
                      height: 64,
                      radius: 10,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _titleCtrl.text.trim().isEmpty
                                ? 'e.g. Nigerian Ijebu Garri (2kg)'
                                : _titleCtrl.text.trim(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            _packSizeCtrl.text.trim().isNotEmpty
                                ? '${_packSizeCtrl.text.trim()} · ${kOriginCountries[_originCountry] ?? _originCountry}'
                                : kOriginCountries[_originCountry] ?? 'Nigeria',
                            style: TextStyle(fontSize: 12, color: muted),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Text(
                                _previewFirstPrice > 0
                                    ? formatPounds(_previewFirstPrice, 'gbp')
                                    : '£0.00',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(width: 8),
                              StatusBadge(status: _storageType),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Photos section
          HairlineCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Produce Photos',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  'Upload crisp photos from camera or gallery. Tap a photo to set as storefront cover.',
                  style: TextStyle(fontSize: 12, color: muted),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _uploadingImg
                            ? null
                            : () => _pickAndUploadPhoto(ImageSource.camera),
                        icon: const Icon(Icons.photo_camera_outlined, size: 17),
                        label: const Text('Camera'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _uploadingImg
                            ? null
                            : () => _pickAndUploadPhoto(ImageSource.gallery),
                        icon: const Icon(Icons.photo_library_outlined, size: 17),
                        label: Text(_uploadingImg ? 'Uploading…' : 'Gallery'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _imageUrlCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Or paste image URL',
                          hintText: 'https://…',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: _addImageByUrl,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 48),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                      ),
                      child: const Text('Add'),
                    ),
                  ],
                ),
                if (_galleryUrls.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 82,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _galleryUrls.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 10),
                      itemBuilder: (_, idx) {
                        final url = _galleryUrls[idx];
                        final isCover = _coverUrl == url;
                        return GestureDetector(
                          onTap: () => setState(() => _coverUrl = url),
                          child: Stack(
                            children: [
                              Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: isCover
                                        ? RayvvinColors.teal
                                        : Colors.transparent,
                                    width: 2.2,
                                  ),
                                ),
                                child: SafeProduceImage(
                                  url: url,
                                  width: 78,
                                  height: 78,
                                  radius: 8,
                                ),
                              ),
                              if (isCover)
                                Positioned(
                                  bottom: 4,
                                  left: 4,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 5, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: RayvvinColors.pine,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: const Text(
                                      'COVER',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 9,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                              Positioned(
                                top: 2,
                                right: 2,
                                child: InkWell(
                                  onTap: () => setState(() {
                                    _galleryUrls.removeAt(idx);
                                    if (_coverUrl == url) {
                                      _coverUrl = _galleryUrls.isNotEmpty
                                          ? _galleryUrls.first
                                          : null;
                                    }
                                  }),
                                  child: Container(
                                    padding: const EdgeInsets.all(2),
                                    decoration: const BoxDecoration(
                                      color: Colors.black54,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.close,
                                      size: 13,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Core Product Info
          HairlineCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Item Details',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _titleCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Product Title *',
                    hintText: 'e.g. Fresh Ghanaian Puna Yam',
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _subtitleCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Subtitle',
                          hintText: 'Hand-selected',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _packSizeCtrl,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          labelText: 'Pack / Weight Label',
                          hintText: 'e.g. 2kg bag',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _descCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Description for UK Shoppers',
                    hintText: 'Cooking tips, freshness, provenance, or prep notes…',
                  ),
                ),
                if (_categories.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  const Text(
                    'Rayvvin Storefront Aisles',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: _categories.map((c) {
                      final selected = _selectedCategoryIds.contains(c.id);
                      return FilterChip(
                        label: Text(c.name, style: const TextStyle(fontSize: 12)),
                        selected: selected,
                        onSelected: (v) => setState(() {
                          if (v) {
                            _selectedCategoryIds.add(c.id);
                          } else {
                            _selectedCategoryIds.remove(c.id);
                          }
                        }),
                      );
                    }).toList(),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Multi-pack GBP Pricing & Inventory
          HairlineCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Pack Sizes & GBP (£) Pricing',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                        ),
                        Text(
                          'Offer single, family, or bulk sack packs',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: RayvvinColors.lightMutedInk,
                          ),
                        ),
                      ],
                    ),
                    TextButton.icon(
                      onPressed: _addPackOption,
                      icon: const Icon(Icons.add_rounded, size: 17),
                      label: const Text('Add Pack'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ...List.generate(_packs.length, (index) {
                  final pack = _packs[index];
                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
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
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: pack.titleCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Pack Label',
                                  hintText: 'e.g. 1kg Tub / 5kg Sack',
                                ),
                              ),
                            ),
                            if (_packs.length > 1)
                              IconButton(
                                tooltip: 'Remove pack',
                                onPressed: () => _removePackOption(index),
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  color: RayvvinColors.danger,
                                  size: 20,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: TextField(
                                controller: pack.priceCtrl,
                                onChanged: (_) => setState(() {}),
                                keyboardType: const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                                decoration: const InputDecoration(
                                  labelText: 'Price (£ GBP) *',
                                  prefixText: '£ ',
                                  hintText: '4.99',
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              flex: 2,
                              child: TextField(
                                controller: pack.stockCtrl,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'Stock',
                                  hintText: '20',
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              flex: 3,
                              child: TextField(
                                controller: pack.skuCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'SKU',
                                  hintText: 'Optional',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Cold-Chain, Origin & UK Food Compliance
          HairlineCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Storage, Origin & UK Food Info',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Temperature Handling',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _StorageTile(
                      label: 'Ambient',
                      sub: 'Pantry',
                      icon: Icons.wb_sunny_outlined,
                      selected: _storageType == 'ambient',
                      onTap: () => setState(() => _storageType = 'ambient'),
                    ),
                    const SizedBox(width: 8),
                    _StorageTile(
                      label: 'Chilled',
                      sub: '0–5°C',
                      icon: Icons.thermostat_outlined,
                      selected: _storageType == 'chilled',
                      onTap: () => setState(() => _storageType = 'chilled'),
                    ),
                    const SizedBox(width: 8),
                    _StorageTile(
                      label: 'Frozen',
                      sub: '-18°C',
                      icon: Icons.ac_unit_rounded,
                      selected: _storageType == 'frozen',
                      onTap: () => setState(() => _storageType = 'frozen'),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: DropdownButtonFormField<String>(
                        initialValue: _originCountry,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Origin Country'),
                        items: kOriginCountries.entries
                            .map(
                              (e) => DropdownMenuItem(
                                value: e.key,
                                child: Text(e.value),
                              ),
                            )
                            .toList(),
                        onChanged: (v) =>
                            setState(() => _originCountry = v ?? 'NG'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: _weightCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Weight (g)',
                          hintText: '1000',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _brandCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Brand',
                          hintText: 'e.g. Ayoola / Tropical Sun',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _shelfLifeCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Shelf Life',
                          hintText: 'e.g. 5 days chilled',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _allergensCtrl,
                  decoration: const InputDecoration(
                    labelText: 'UK Allergens (Natasha’s Law)',
                    hintText: 'e.g. Fish, Crustaceans, Peanuts, None',
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Dietary & Produce Tags',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: kDietaryTags.map((tag) {
                    final selected = _selectedDietaryTags.contains(tag);
                    return FilterChip(
                      label: Text(tag, style: const TextStyle(fontSize: 11.5)),
                      selected: selected,
                      onSelected: (v) => setState(() {
                        if (v) {
                          _selectedDietaryTags.add(tag);
                        } else {
                          _selectedDietaryTags.remove(tag);
                        }
                      }),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StorageTile extends StatelessWidget {
  const _StorageTile({
    required this.label,
    required this.sub,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String sub;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
          decoration: BoxDecoration(
            color: selected
                ? RayvvinColors.pine
                : (isDark ? RayvvinColors.darkCanvas : RayvvinColors.lightCanvas),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected
                  ? RayvvinColors.pine
                  : (isDark ? RayvvinColors.darkLine : RayvvinColors.lightLine),
            ),
          ),
          child: Column(
            children: [
              Icon(
                icon,
                size: 18,
                color: selected
                    ? RayvvinColors.mintBright
                    : (isDark
                        ? RayvvinColors.darkMutedInk
                        : RayvvinColors.lightMutedInk),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : null,
                ),
              ),
              Text(
                sub,
                style: TextStyle(
                  fontSize: 10,
                  color: selected
                      ? Colors.white70
                      : (isDark
                          ? RayvvinColors.darkMutedInk
                          : RayvvinColors.lightMutedInk),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
