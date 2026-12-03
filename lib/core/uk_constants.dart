import 'dart:math';
import 'package:intl/intl.dart';

class RayvvinConfig {
  RayvvinConfig._();

  static const String supabaseUrl = 'https://qqhnbezrwcbdyidfudcs.supabase.co';
  static const String supabaseAnonKey =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InFxaG5iZXpyd2NiZHlpZGZ1ZGNzIiwicm9sZSI6ImFub24iLCJpYXQiOjE3MzkxOTg0MTIsImV4cCI6MjA1NDc3NDQxMn0.CkpiVMx25MMW00o1KdTAV61PmDBHK3Xkly1EglpESoY';

  static const String defaultSalesChannelId = 'sc_01JKTTMNQDSX3CY2T57GCZTCQM';
  static const String ukRegionId = 'reg_01JMWCE1MTA2V95CGR8DNH709C';
  static const String mediaBucket = 'rayvvin';
  static const String primaryCurrency = 'gbp';
  static const String storefrontUrl = 'https://rayvvin.com';
  static const String supportEmail = 'merchants@rayvvin.com';

  static const String defaultMedusaBaseUrl = String.fromEnvironment(
    'MEDUSA_BASE_URL',
    defaultValue: 'https://medusa-ecommerce-4n4n.onrender.com',
  );
}

final NumberFormat _gbpFormat = NumberFormat.currency(
  locale: 'en_GB',
  symbol: '£',
  decimalDigits: 2,
);

String currencySymbol(String? code) {
  switch ((code ?? 'gbp').toLowerCase()) {
    case 'gbp':
      return '£';
    case 'usd':
      return '\$';
    case 'eur':
      return '€';
    default:
      return '${(code ?? 'GBP').toUpperCase()} ';
  }
}

/// Formats Medusa minor units (pence -> £ GBP).
String formatPence(num? minor, [String? currencyCode = 'gbp']) {
  final major = (minor ?? 0) / 100.0;
  final c = (currencyCode ?? 'gbp').toLowerCase();
  if (c == 'gbp') return _gbpFormat.format(major);
  return '${currencySymbol(c)}${NumberFormat('#,##0.00', 'en_GB').format(major)}';
}

/// Formats major decimal units (pounds -> £ GBP, used in wallet & payouts).
String formatPounds(num? major, [String? currencyCode = 'gbp']) {
  final val = (major ?? 0).toDouble();
  final c = (currencyCode ?? 'gbp').toLowerCase();
  if (c == 'gbp') return _gbpFormat.format(val);
  return '${currencySymbol(c)}${NumberFormat('#,##0.00', 'en_GB').format(val)}';
}

String formatUkDate(DateTime? dt, {bool withTime = false}) {
  if (dt == null) return '—';
  final local = dt.toLocal();
  final pattern = withTime ? 'dd MMM yyyy, HH:mm' : 'dd MMM yyyy';
  try {
    return DateFormat(pattern, 'en_GB').format(local);
  } catch (_) {
    return DateFormat(pattern).format(local);
  }
}

String formatSortCode(String raw) {
  final digits = raw.replaceAll(RegExp(r'\D'), '');
  final clipped = digits.length > 6 ? digits.substring(0, 6) : digits;
  if (clipped.length <= 2) return clipped;
  if (clipped.length <= 4) return '${clipped.substring(0, 2)}-${clipped.substring(2)}';
  return '${clipped.substring(0, 2)}-${clipped.substring(2, 4)}-${clipped.substring(4)}';
}

bool isValidSortCode(String raw) => raw.replaceAll(RegExp(r'\D'), '').length == 6;

bool isValidUkAccountNumber(String raw) =>
    RegExp(r'^\d{8}$').hasMatch(raw.replaceAll(RegExp(r'\D'), ''));

String formatUkPostcode(String raw) {
  final clean = raw.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
  if (clean.length > 3) {
    return '${clean.substring(0, clean.length - 3)} ${clean.substring(clean.length - 3)}';
  }
  return clean;
}

String extractSafeString(dynamic value) {
  if (value == null) return '';
  if (value is String) {
    final t = value.trim();
    return (t == '[object Object]' || t == '{}') ? '' : t;
  }
  if (value is num || value is bool) return value.toString();
  if (value is Map) {
    for (final k in ['name', 'label', 'title', 'value', 'country', 'address']) {
      final v = value[k];
      if (v is String && v.trim().isNotEmpty) return v.trim();
    }
  }
  return '';
}

String generateMedusaId(String prefix) {
  const chars = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';
  final rng = Random.secure();
  final buf = StringBuffer('${prefix}_');
  for (int i = 0; i < 26; i++) {
    buf.write(chars[rng.nextInt(chars.length)]);
  }
  return buf.toString();
}

const List<String> kUkDiasporaCities = [
  'London (Peckham / Southwark)',
  'London (Brixton / Lambeth)',
  'London (Barking & Dagenham)',
  'London (Thamesmead / Greenwich)',
  'London (Tottenham / Haringey)',
  'London (Hackney / Dalston)',
  'London (Lewisham / Deptford)',
  'London (Croydon)',
  'Manchester',
  'Birmingham',
  'Leeds',
  'Liverpool',
  'Bristol',
  'Nottingham',
  'Sheffield',
  'Leicester',
  'Coventry',
  'Lincoln',
  'Glasgow',
  'Edinburgh',
  'Aberdeen',
  'Cardiff',
  'Newcastle upon Tyne',
  'Milton Keynes',
  'Luton',
  'Reading',
  'Southampton',
  'Belfast',
];

const Map<String, String> kUkShopSpecialties = {
  'african_groceries': 'African & Nigerian Supermarket',
  'fresh_produce': 'Fresh Yams, Plantain & Leafy Greens',
  'butcher_fish': 'Halal Meats, Dried & Smoked Fish',
  'swallow_grains': 'Swallow Flours, Garri, Rice & Grains',
  'spices_oils': 'Palm Oil, Soup Condiments & Spices',
  'snacks_drinks': 'Nigerian Snacks, Bakery & Beverages',
  'herbal_wellness': 'Herbal Extracts & Natural Wellness',
  'beauty_hair': 'Afro Haircare, Cosmetics & Skincare',
  'heritage_fashion': 'Ankara, Aso-Oke & Diaspora Fashion',
};

const List<Map<String, String>> kUkBanks = [
  {'name': 'Barclays UK', 'code': 'BARC'},
  {'name': 'HSBC UK', 'code': 'HSBC'},
  {'name': 'Lloyds Bank', 'code': 'LOYD'},
  {'name': 'NatWest', 'code': 'NWBK'},
  {'name': 'Santander UK', 'code': 'ABBY'},
  {'name': 'Monzo Business', 'code': 'MONZ'},
  {'name': 'Starling Bank', 'code': 'SRLG'},
  {'name': 'Revolut Business UK', 'code': 'REVOGB21'},
  {'name': 'Tide Business', 'code': 'TIDE'},
  {'name': 'Metro Bank', 'code': 'MYMB'},
  {'name': 'Halifax', 'code': 'HLFX'},
  {'name': 'Nationwide Building Society', 'code': 'NAIA'},
  {'name': 'TSB Bank', 'code': 'TSBS'},
  {'name': 'Virgin Money UK', 'code': 'CLYD'},
  {'name': 'Wise Business UK', 'code': 'TRWIGB2L'},
];

class UkCourierOption {
  const UkCourierOption({
    required this.id,
    required this.label,
    required this.eta,
    required this.mode,
    this.coldChain = false,
    required this.buildUrl,
  });

  final String id;
  final String label;
  final String eta;
  final String mode;
  final bool coldChain;
  final String Function(String code) buildUrl;
}

final List<UkCourierOption> kUkCouriers = [
  UkCourierOption(
    id: 'royal_mail_24',
    label: 'Royal Mail Tracked 24',
    eta: 'Next working day',
    mode: 'uk_courier',
    buildUrl: (c) =>
        'https://www.royalmail.com/track-your-item#/tracking-results/${Uri.encodeComponent(c)}',
  ),
  UkCourierOption(
    id: 'royal_mail_48',
    label: 'Royal Mail Tracked 48',
    eta: '2–3 working days',
    mode: 'uk_courier',
    buildUrl: (c) =>
        'https://www.royalmail.com/track-your-item#/tracking-results/${Uri.encodeComponent(c)}',
  ),
  UkCourierOption(
    id: 'dpd_next_day',
    label: 'DPD Next Day (1-hr slot)',
    eta: 'Next day UK-wide',
    mode: 'uk_courier',
    buildUrl: (c) =>
        'https://track.dpd.co.uk/search?reference=${Uri.encodeComponent(c)}',
  ),
  UkCourierOption(
    id: 'dpd_chilled',
    label: 'DPD Fresh / Chilled Box',
    eta: 'Next day insulated cold-chain',
    mode: 'chilled_courier',
    coldChain: true,
    buildUrl: (c) =>
        'https://track.dpd.co.uk/search?reference=${Uri.encodeComponent(c)}',
  ),
  UkCourierOption(
    id: 'evri_standard',
    label: 'Evri ParcelShop / Standard',
    eta: '2–4 working days',
    mode: 'uk_courier',
    buildUrl: (c) =>
        'https://www.evri.com/track/parcel/${Uri.encodeComponent(c)}',
  ),
  UkCourierOption(
    id: 'parcelforce_24',
    label: 'Parcelforce Express 24 (Heavy Sacks)',
    eta: 'Next day · up to 30kg',
    mode: 'uk_courier',
    buildUrl: (c) =>
        'https://www.parcelforce.com/track-trace?trackNumber=${Uri.encodeComponent(c)}',
  ),
  UkCourierOption(
    id: 'local_van',
    label: 'Local Shop Van / Same-Day',
    eta: 'Same day in local UK postcodes',
    mode: 'local_van',
    coldChain: true,
    buildUrl: (_) => '',
  ),
  UkCourierOption(
    id: 'click_collect',
    label: 'In-Store Click & Collect',
    eta: 'Ready at shop counter',
    mode: 'click_collect',
    buildUrl: (_) => '',
  ),
];

const Map<String, Map<String, String>> kUkDeliveryModes = {
  'uk_courier': {
    'label': 'UK Nationwide Courier',
    'desc': 'Royal Mail Tracked 24/48, DPD, Evri & Parcelforce UK-wide',
  },
  'chilled_courier': {
    'label': 'Chilled & Frozen Cold-Chain',
    'desc': 'Insulated ice-pack boxes for fresh vegetables, meats & fish',
  },
  'local_van': {
    'label': 'Local Same-Day Van',
    'desc': 'Direct drop-off within your surrounding UK postcodes',
  },
  'click_collect': {
    'label': 'In-Store Click & Collect',
    'desc': 'Shoppers pay in GBP online and collect from your shop counter',
  },
};

const List<String> kDietaryTags = [
  'Halal',
  'Vegan',
  'Vegetarian',
  'Gluten-Free',
  'Fresh Produce',
  'Sun-Dried',
  'Smoked',
  'Organic',
  'No Preservatives',
  'Family Pack',
];

const Map<String, String> kOriginCountries = {
  'NG': 'Nigeria',
  'GB': 'United Kingdom',
  'GH': 'Ghana',
  'CM': 'Cameroon',
  'KE': 'Kenya',
  'ZA': 'South Africa',
  'CI': "Côte d'Ivoire",
  'SL': 'Sierra Leone',
  'UG': 'Uganda',
  'JM': 'Jamaica',
};

const Map<String, String> kDefaultOpeningHours = {
  'mon': '09:00 - 19:00',
  'tue': '09:00 - 19:00',
  'wed': '09:00 - 19:00',
  'thu': '09:00 - 19:00',
  'fri': '09:00 - 20:00',
  'sat': '09:00 - 20:00',
  'sun': '11:00 - 17:00',
};
