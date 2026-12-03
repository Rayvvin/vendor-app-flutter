import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../core/rayvvin_theme.dart';
import '../core/uk_constants.dart';
import '../services/rayvvin_api.dart';
import '../state/merchant_session.dart';
import '../widgets/studio_widgets.dart';

class ShopProfileScreen extends StatefulWidget {
  const ShopProfileScreen({super.key});

  @override
  State<ShopProfileScreen> createState() => _ShopProfileScreenState();
}

class _ShopProfileScreenState extends State<ShopProfileScreen> {
  final ImagePicker _picker = ImagePicker();

  final _nameCtrl = TextEditingController();
  final _taglineCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _countyCtrl = TextEditingController();
  final _postcodeCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _authorityCtrl = TextEditingController();
  final _companyNoCtrl = TextEditingController();
  final _vatNoCtrl = TextEditingController();

  final Map<String, TextEditingController> _hoursCtrls = {};

  String _specialty = 'african_groceries';
  String _city = kUkDiasporaCities.first;
  String _hygieneRating = '5';
  String _logoUrl = '';
  String _bannerUrl = '';
  bool _saving = false;
  bool _uploading = false;

  static const _dayLabels = {
    'mon': 'Monday',
    'tue': 'Tuesday',
    'wed': 'Wednesday',
    'thu': 'Thursday',
    'fri': 'Friday',
    'sat': 'Saturday',
    'sun': 'Sunday',
  };

  @override
  void initState() {
    super.initState();
    final shop = context.read<MerchantSession>().identity?.shop;
    _nameCtrl.text = shop?.name ?? '';
    _taglineCtrl.text = shop?.tagline ?? '';
    _descCtrl.text = shop?.description ?? '';
    _addressCtrl.text = shop?.address ?? '';
    _countyCtrl.text = shop?.county ?? '';
    _postcodeCtrl.text = shop?.postcode ?? '';
    _phoneCtrl.text = shop?.phone ?? '';
    _authorityCtrl.text = shop?.localAuthority ?? '';
    _companyNoCtrl.text = shop?.companyNumber ?? '';
    _vatNoCtrl.text = shop?.vatNumber ?? '';
    _logoUrl = shop?.logoUrl ?? '';
    _bannerUrl = shop?.bannerUrl ?? '';

    if (shop != null && kUkShopSpecialties.containsKey(shop.specialty)) {
      _specialty = shop.specialty;
    }
    if (shop != null && kUkDiasporaCities.contains(shop.city)) {
      _city = shop.city;
    }
    if (shop != null && shop.foodHygieneRating.isNotEmpty) {
      _hygieneRating = shop.foodHygieneRating;
    }

    final hrs = shop?.openingHours ?? kDefaultOpeningHours;
    for (final key in _dayLabels.keys) {
      _hoursCtrls[key] = TextEditingController(
        text: hrs[key] ?? kDefaultOpeningHours[key] ?? '09:00 - 19:00',
      );
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _taglineCtrl.dispose();
    _descCtrl.dispose();
    _addressCtrl.dispose();
    _countyCtrl.dispose();
    _postcodeCtrl.dispose();
    _phoneCtrl.dispose();
    _authorityCtrl.dispose();
    _companyNoCtrl.dispose();
    _vatNoCtrl.dispose();
    for (final c in _hoursCtrls.values) {
      c.dispose();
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

  Future<void> _uploadAsset({required bool isBanner}) async {
    try {
      final file = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: isBanner ? 1800 : 800,
        imageQuality: 85,
      );
      if (file == null) return;
      setState(() => _uploading = true);
      final bytes = await file.readAsBytes();
      final url = await RayvvinApi.instance.uploadImageBytes(
        bytes,
        file.name,
        folder: isBanner ? 'banners' : 'logos',
      );
      if (!mounted) return;
      setState(() {
        if (isBanner) {
          _bannerUrl = url;
        } else {
          _logoUrl = url;
        }
      });
      _toast(isBanner ? 'Shop banner uploaded.' : 'Shop logo uploaded.');
    } catch (e) {
      _toast('Upload failed: $e', error: true);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _save() async {
    final session = context.read<MerchantSession>();
    final shop = session.identity?.shop;
    if (shop == null) return;
    if (_nameCtrl.text.trim().isEmpty) {
      _toast('Shop name cannot be empty.', error: true);
      return;
    }
    setState(() => _saving = true);
    try {
      final openingHours = <String, String>{};
      _hoursCtrls.forEach((k, v) => openingHours[k] = v.text.trim());

      final nextMeta = Map<String, dynamic>.from(shop.metadata)
        ..['tagline'] = _taglineCtrl.text.trim()
        ..['description'] = _descCtrl.text.trim()
        ..['specialty'] = _specialty
        ..['address'] = _addressCtrl.text.trim()
        ..['city'] = _city
        ..['county'] = _countyCtrl.text.trim()
        ..['postcode'] = formatUkPostcode(_postcodeCtrl.text)
        ..['phone'] = _phoneCtrl.text.trim()
        ..['food_hygiene_rating'] = _hygieneRating
        ..['local_authority'] = _authorityCtrl.text.trim()
        ..['company_number'] = _companyNoCtrl.text.trim().toUpperCase()
        ..['vat_number'] = _vatNoCtrl.text.trim().toUpperCase()
        ..['logo'] = _logoUrl
        ..['banner'] = _bannerUrl
        ..['opening_hours'] = openingHours
        ..['country_code'] = 'gb'
        ..['country'] = 'United Kingdom';

      await RayvvinApi.instance.updateShopProfile(
        shop.id,
        name: _nameCtrl.text,
        metadata: nextMeta,
      );
      await session.refreshIdentity();
      _toast('UK shop profile saved.');
      if (mounted) Navigator.pop(context);
    } catch (e) {
      _toast('Could not save profile: $e', error: true);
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
        title: const Text(
          'UK Shop Profile & Hours',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : _save,
            child: Text(
              _saving ? 'Saving…' : 'Save',
              style: TextStyle(
                color: isDark ? RayvvinColors.mintBright : RayvvinColors.pine,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
        children: [
          // Visual Branding (Logo & Banner)
          HairlineCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Storefront Branding',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                Stack(
                  children: [
                    SafeProduceImage(
                      url: _bannerUrl,
                      width: double.infinity,
                      height: 118,
                      radius: 10,
                    ),
                    Positioned(
                      right: 8,
                      bottom: 8,
                      child: FilledButton.icon(
                        onPressed: _uploading
                            ? null
                            : () => _uploadAsset(isBanner: true),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 34),
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                        ),
                        icon: const Icon(Icons.photo_outlined, size: 15),
                        label: Text(
                          _uploading ? 'Uploading…' : 'Banner',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    SafeProduceImage(
                      url: _logoUrl,
                      width: 56,
                      height: 56,
                      radius: 12,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Shop Logo',
                            style: TextStyle(
                                fontSize: 13.5, fontWeight: FontWeight.w700),
                          ),
                          Text(
                            'Shown next to your produce listings on Rayvvin UK.',
                            style: TextStyle(fontSize: 11.5, color: muted),
                          ),
                        ],
                      ),
                    ),
                    OutlinedButton(
                      onPressed: _uploading
                          ? null
                          : () => _uploadAsset(isBanner: false),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 36),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                      child: const Text('Upload'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Identity & UK Location
          HairlineCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'UK Storefront Identity & Address',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _nameCtrl,
                  decoration: const InputDecoration(labelText: 'UK Shop Name *'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _taglineCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Short Tagline',
                    hintText: 'e.g. Fresh Nigerian & West African groceries in Peckham',
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: _specialty,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Primary Specialty'),
                  items: kUkShopSpecialties.entries
                      .map(
                        (e) => DropdownMenuItem(
                          value: e.key,
                          child: Text(e.value, overflow: TextOverflow.ellipsis),
                        ),
                      )
                      .toList(),
                  onChanged: (v) => setState(() => _specialty = v ?? _specialty),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _descCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'About Your Shop',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _addressCtrl,
                  decoration: const InputDecoration(
                    labelText: 'UK Street Address',
                    hintText: 'e.g. 42 Rye Lane, Peckham',
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: _city,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'UK City / Borough'),
                  items: kUkDiasporaCities
                      .map(
                        (c) => DropdownMenuItem(
                          value: c,
                          child: Text(c, overflow: TextOverflow.ellipsis),
                        ),
                      )
                      .toList(),
                  onChanged: (v) => setState(() => _city = v ?? _city),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _countyCtrl,
                        decoration: const InputDecoration(
                          labelText: 'County',
                          hintText: 'Greater London',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _postcodeCtrl,
                        textCapitalization: TextCapitalization.characters,
                        decoration: const InputDecoration(
                          labelText: 'UK Postcode',
                          hintText: 'SE15 5BS',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Shop Phone (+44)',
                    hintText: '+44 20 7946 0123',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // UK Compliance (FSA Hygiene, Companies House, VAT)
          HairlineCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'UK Food Hygiene & Business Compliance',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _hygieneRating,
                  isExpanded: true,
                  decoration:
                      const InputDecoration(labelText: 'FSA Food Hygiene Rating'),
                  items: const [
                    DropdownMenuItem(value: '5', child: Text('5 — Very Good')),
                    DropdownMenuItem(value: '4', child: Text('4 — Good')),
                    DropdownMenuItem(value: '3', child: Text('3 — Satisfactory')),
                    DropdownMenuItem(
                        value: '2', child: Text('2 — Improvement Necessary')),
                    DropdownMenuItem(
                        value: 'awaiting', child: Text('Awaiting Inspection')),
                    DropdownMenuItem(value: 'na', child: Text('Not Applicable')),
                  ],
                  onChanged: (v) => setState(() => _hygieneRating = v ?? '5'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _authorityCtrl,
                  decoration: const InputDecoration(
                    labelText: 'UK Local Council / Authority',
                    hintText: 'e.g. London Borough of Southwark',
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _companyNoCtrl,
                        textCapitalization: TextCapitalization.characters,
                        decoration: const InputDecoration(
                          labelText: 'Companies House No',
                          hintText: '12345678',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _vatNoCtrl,
                        textCapitalization: TextCapitalization.characters,
                        decoration: const InputDecoration(
                          labelText: 'UK VAT Number',
                          hintText: 'GB 123 4567 89',
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Mon-Sun UK Opening Hours
          HairlineCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'UK Opening & Collection Hours',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  'Enter opening times (e.g. 09:00 - 19:00) or "Closed".',
                  style: TextStyle(fontSize: 12, color: muted),
                ),
                const SizedBox(height: 12),
                ..._dayLabels.entries.map(
                  (e) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 96,
                          child: Text(
                            e.value,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Expanded(
                          child: TextField(
                            controller: _hoursCtrls[e.key],
                            decoration: const InputDecoration(
                              isDense: true,
                              hintText: '09:00 - 19:00',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: const Icon(Icons.check_rounded, size: 18),
            label: Text(_saving ? 'Saving…' : 'Save UK Shop Profile'),
          ),
        ],
      ),
    );
  }
}
