import '../core/uk_constants.dart';

class ShopRecord {
  ShopRecord({
    required this.id,
    required this.name,
    required this.defaultCurrencyCode,
    this.defaultSalesChannelId,
    required this.metadata,
  });

  final String id;
  final String name;
  final String defaultCurrencyCode;
  final String? defaultSalesChannelId;
  final Map<String, dynamic> metadata;

  String get city => extractSafeString(metadata['city']);
  String get county => extractSafeString(metadata['county'] ?? metadata['province']);
  String get postcode => extractSafeString(metadata['postcode'] ?? metadata['postal_code']).toUpperCase();
  String get address => extractSafeString(metadata['address']);
  String get phone => extractSafeString(metadata['phone']);
  String get tagline => extractSafeString(metadata['tagline']);
  String get description => extractSafeString(metadata['description']);
  String get specialty => extractSafeString(metadata['specialty']).isEmpty
      ? 'african_groceries'
      : extractSafeString(metadata['specialty']);
  String get foodHygieneRating => extractSafeString(metadata['food_hygiene_rating']);
  String get localAuthority => extractSafeString(metadata['local_authority']);
  String get companyNumber => extractSafeString(metadata['company_number']);
  String get vatNumber => extractSafeString(metadata['vat_number']);
  String get bannerUrl => extractSafeString(metadata['banner'] ?? metadata['banner_url']);
  String get logoUrl => extractSafeString(metadata['logo']);
  String get tradingStatus {
    final s = extractSafeString(metadata['trading_status']).toLowerCase();
    if (s == 'busy' || s == 'paused') return s;
    return 'open';
  }

  List<String> get deliveryModes {
    final raw = metadata['delivery_modes'];
    if (raw is List) {
      return raw.map((e) => e.toString()).where((e) => e.isNotEmpty).toList();
    }
    return ['uk_courier', 'click_collect'];
  }

  Map<String, String> get openingHours {
    final raw = metadata['opening_hours'];
    final map = Map<String, String>.from(kDefaultOpeningHours);
    if (raw is Map) {
      raw.forEach((k, v) {
        if (v != null) map[k.toString()] = v.toString();
      });
    }
    return map;
  }

  String get locationLabel {
    final parts = [city, postcode].where((s) => s.isNotEmpty).toList();
    if (parts.isNotEmpty) return parts.join(' · ');
    if (county.isNotEmpty) return county;
    return 'United Kingdom';
  }

  factory ShopRecord.fromMap(Map<String, dynamic> map) {
    final rawMeta = map['metadata'];
    return ShopRecord(
      id: map['id'].toString(),
      name: extractSafeString(map['name']).isEmpty
          ? 'Rayvvin UK Shop'
          : extractSafeString(map['name']),
      defaultCurrencyCode:
          (map['default_currency_code']?.toString() ?? 'gbp').toLowerCase(),
      defaultSalesChannelId: map['default_sales_channel_id']?.toString(),
      metadata: rawMeta is Map ? Map<String, dynamic>.from(rawMeta) : {},
    );
  }
}

class MerchantIdentity {
  MerchantIdentity({
    required this.authUserId,
    required this.medusaUserId,
    required this.email,
    required this.firstName,
    required this.lastName,
    required this.phone,
    required this.role,
    required this.shop,
    required this.walletId,
    required this.metadata,
  });

  final String authUserId;
  final String? medusaUserId;
  final String email;
  final String firstName;
  final String lastName;
  final String phone;
  final String role;
  final ShopRecord? shop;
  final String? walletId;
  final Map<String, dynamic> metadata;

  String? get storeId => shop?.id;
  String get fullName {
    final n = '$firstName $lastName'.trim();
    if (n.isNotEmpty) return n;
    return shop?.name ?? email;
  }

  String get initials {
    final parts = fullName.trim().split(RegExp(r'\s+'));
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return fullName.substring(0, fullName.length >= 2 ? 2 : 1).toUpperCase();
  }
}

class CategoryRecord {
  const CategoryRecord({required this.id, required this.name});
  final String id;
  final String name;
}

class VariantRecord {
  VariantRecord({
    required this.id,
    required this.title,
    this.sku,
    required this.inventoryQuantity,
    this.allowBackorder = false,
    this.pricePence = 0,
    this.currencyCode = 'gbp',
    this.priceId,
    this.isNew = false,
  });

  final String id;
  String title;
  String? sku;
  int inventoryQuantity;
  bool allowBackorder;
  int pricePence;
  String currencyCode;
  String? priceId;
  bool isNew;
}

class ProductRecord {
  ProductRecord({
    required this.id,
    required this.title,
    this.subtitle,
    this.description,
    this.handle,
    required this.status,
    this.thumbnail,
    this.storeId,
    this.originCountry,
    this.weightGrams,
    required this.metadata,
    this.variants = const [],
    this.categories = const [],
    this.galleryUrls = const [],
    this.hasSalesChannel = true,
    this.createdAt,
  });

  final String id;
  final String title;
  final String? subtitle;
  final String? description;
  final String? handle;
  final String status;
  final String? thumbnail;
  final String? storeId;
  final String? originCountry;
  final int? weightGrams;
  final Map<String, dynamic> metadata;
  final List<VariantRecord> variants;
  final List<CategoryRecord> categories;
  final List<String> galleryUrls;
  final bool hasSalesChannel;
  final DateTime? createdAt;

  String get storageType {
    final s = extractSafeString(metadata['storage_type']).toLowerCase();
    if (s == 'chilled' || s == 'frozen') return s;
    return 'ambient';
  }

  String get packSize => extractSafeString(metadata['pack_size']);
  String get brand => extractSafeString(metadata['brand']);
  String get allergens => extractSafeString(metadata['allergens']);
  String get shelfLife => extractSafeString(metadata['shelf_life']);

  List<String> get dietaryTags {
    final raw = metadata['dietary_tags'];
    if (raw is List) return raw.map((e) => e.toString()).toList();
    return [];
  }

  int get totalStock =>
      variants.fold(0, (sum, v) => sum + v.inventoryQuantity);

  int? get primaryPricePence {
    for (final v in variants) {
      if (v.pricePence > 0) return v.pricePence;
    }
    return null;
  }

  String get primaryCurrency {
    for (final v in variants) {
      if (v.pricePence > 0) return v.currencyCode;
    }
    return 'gbp';
  }
}

class OrderLineItem {
  const OrderLineItem({
    required this.id,
    required this.title,
    this.description,
    this.thumbnail,
    required this.unitPricePence,
    required this.quantity,
    required this.fulfilledQuantity,
  });

  final String id;
  final String title;
  final String? description;
  final String? thumbnail;
  final int unitPricePence;
  final int quantity;
  final int fulfilledQuantity;

  int get lineTotalPence => unitPricePence * quantity;
}

class UkAddressRecord {
  const UkAddressRecord({
    required this.id,
    this.firstName,
    this.lastName,
    this.address1,
    this.address2,
    this.city,
    this.province,
    this.postalCode,
    this.phone,
  });

  final String id;
  final String? firstName;
  final String? lastName;
  final String? address1;
  final String? address2;
  final String? city;
  final String? province;
  final String? postalCode;
  final String? phone;

  String get recipientName {
    final n = '${firstName ?? ''} ${lastName ?? ''}'.trim();
    return n.isEmpty ? 'UK Shopper' : n;
  }

  String get shortLocation {
    final parts = [city ?? '', postalCode ?? ''].where((s) => s.trim().isNotEmpty).toList();
    return parts.isEmpty ? 'United Kingdom' : parts.join(' · ');
  }

  factory UkAddressRecord.fromMap(Map<String, dynamic> m) => UkAddressRecord(
        id: m['id'].toString(),
        firstName: m['first_name']?.toString(),
        lastName: m['last_name']?.toString(),
        address1: m['address_1']?.toString(),
        address2: m['address_2']?.toString(),
        city: m['city']?.toString(),
        province: m['province']?.toString(),
        postalCode: m['postal_code']?.toString(),
        phone: m['phone']?.toString(),
      );
}

class FulfillmentRecord {
  const FulfillmentRecord({
    required this.id,
    required this.orderId,
    required this.carrier,
    required this.trackingNumber,
    required this.trackingUrl,
    required this.dispatchMode,
    this.notes,
    this.shippedAt,
    required this.createdAt,
    this.orderDisplayId,
    this.orderEmail,
  });

  final String id;
  final String orderId;
  final String carrier;
  final String trackingNumber;
  final String trackingUrl;
  final String dispatchMode;
  final String? notes;
  final DateTime? shippedAt;
  final DateTime createdAt;
  final int? orderDisplayId;
  final String? orderEmail;
}

class OrderRecord {
  OrderRecord({
    required this.id,
    required this.displayId,
    required this.status,
    required this.fulfillmentStatus,
    required this.paymentStatus,
    required this.email,
    required this.currencyCode,
    this.storeId,
    this.cartId,
    this.customerId,
    this.shippingAddressId,
    required this.createdAt,
    this.metadata = const {},
    this.totalPence = 0,
    this.itemsCount = 0,
    this.shippingCity,
    this.shippingPostcode,
    this.paymentRailLabel,
  });

  final String id;
  final int displayId;
  final String status;
  final String fulfillmentStatus;
  String paymentStatus;
  final String email;
  final String currencyCode;
  final String? storeId;
  final String? cartId;
  final String? customerId;
  final String? shippingAddressId;
  final DateTime createdAt;
  final Map<String, dynamic> metadata;
  int totalPence;
  int itemsCount;
  String? shippingCity;
  String? shippingPostcode;
  String? paymentRailLabel;

  bool get needsPacking =>
      fulfillmentStatus == 'not_fulfilled' && status != 'canceled';

  factory OrderRecord.fromMap(Map<String, dynamic> m) => OrderRecord(
        id: m['id'].toString(),
        displayId: (m['display_id'] as num?)?.toInt() ?? 0,
        status: m['status']?.toString() ?? 'pending',
        fulfillmentStatus: m['fulfillment_status']?.toString() ?? 'not_fulfilled',
        paymentStatus: m['payment_status']?.toString() ?? 'awaiting',
        email: m['email']?.toString() ?? '',
        currencyCode: (m['currency_code']?.toString() ?? 'gbp').toLowerCase(),
        storeId: m['store_id']?.toString(),
        cartId: m['cart_id']?.toString(),
        customerId: m['customer_id']?.toString(),
        shippingAddressId: m['shipping_address_id']?.toString(),
        createdAt: DateTime.tryParse(m['created_at']?.toString() ?? '') ?? DateTime.now(),
        metadata: m['metadata'] is Map
            ? Map<String, dynamic>.from(m['metadata'] as Map)
            : const {},
      );
}

class OrderNoteRecord {
  const OrderNoteRecord({
    required this.id,
    required this.value,
    required this.createdAt,
  });
  final String id;
  final String value;
  final DateTime createdAt;
}

class WalletAccountRecord {
  const WalletAccountRecord({
    required this.id,
    required this.walletId,
    required this.currency,
    required this.balance,
    this.accountNumber,
  });

  final String id;
  final String walletId;
  final String currency;
  final double balance;
  final String? accountNumber;
}

class WalletTransactionRecord {
  const WalletTransactionRecord({
    required this.id,
    required this.transactionId,
    required this.amount,
    required this.currency,
    required this.type,
    required this.status,
    required this.metadata,
    required this.createdAt,
  });

  final String id;
  final String transactionId;
  final double amount;
  final String currency;
  final String type;
  final String status;
  final Map<String, dynamic> metadata;
  final DateTime createdAt;

  String get reference =>
      extractSafeString(metadata['reference']).isNotEmpty
          ? extractSafeString(metadata['reference'])
          : extractSafeString(metadata['order_id']).isNotEmpty
              ? extractSafeString(metadata['order_id'])
              : transactionId.substring(0, transactionId.length > 14 ? 14 : transactionId.length);
}

class UkBankAccountRecord {
  const UkBankAccountRecord({
    required this.id,
    required this.bankName,
    required this.sortCode,
    required this.accountNumber,
    required this.accountName,
    this.iban = '',
    this.isVerified = true,
  });

  final String id;
  final String bankName;
  final String sortCode;
  final String accountNumber;
  final String accountName;
  final String iban;
  final bool isVerified;

  String get maskedAccount =>
      accountNumber.length >= 4 ? '•••• ${accountNumber.substring(accountNumber.length - 4)}' : accountNumber;

  factory UkBankAccountRecord.fromMap(Map<String, dynamic> m) => UkBankAccountRecord(
        id: m['id'].toString(),
        bankName: m['bank_name']?.toString() ?? 'UK Bank',
        sortCode: formatSortCode(m['sort_code']?.toString() ?? ''),
        accountNumber: m['account_number']?.toString() ?? '',
        accountName: m['account_name']?.toString() ?? '',
        iban: m['iban']?.toString() ?? '',
        isVerified: m['is_verified'] != false,
      );
}

class PayoutRecord {
  const PayoutRecord({
    required this.id,
    required this.amount,
    required this.currency,
    required this.status,
    required this.reference,
    this.note = '',
    required this.bankSnapshot,
    required this.createdAt,
  });

  final String id;
  final double amount;
  final String currency;
  final String status;
  final String reference;
  final String note;
  final Map<String, dynamic> bankSnapshot;
  final DateTime createdAt;

  factory PayoutRecord.fromMap(Map<String, dynamic> m) => PayoutRecord(
        id: m['id'].toString(),
        amount: double.tryParse(m['amount']?.toString() ?? '0') ?? 0,
        currency: (m['currency']?.toString() ?? 'gbp').toLowerCase(),
        status: m['status']?.toString() ?? 'processing',
        reference: m['reference']?.toString() ?? '',
        note: m['note']?.toString() ?? '',
        bankSnapshot: m['bank_account_snapshot'] is Map
            ? Map<String, dynamic>.from(m['bank_account_snapshot'] as Map)
            : {},
        createdAt: DateTime.tryParse(m['created_at']?.toString() ?? '') ?? DateTime.now(),
      );
}

class ShopperSummary {
  const ShopperSummary({
    required this.id,
    required this.email,
    required this.displayName,
    this.phone,
    required this.orderCount,
    required this.totalSpentPence,
    this.lastOrderAt,
    this.lastLocation = 'United Kingdom',
    required this.orders,
  });

  final String id;
  final String email;
  final String displayName;
  final String? phone;
  final int orderCount;
  final int totalSpentPence;
  final DateTime? lastOrderAt;
  final String lastLocation;
  final List<OrderRecord> orders;
}

class PromotionRecord {
  const PromotionRecord({
    required this.id,
    required this.ruleId,
    required this.code,
    required this.isDisabled,
    required this.ruleType,
    required this.value,
    this.description = '',
    this.usageCount = 0,
    this.usageLimit,
    this.endsAt,
  });

  final String id;
  final String ruleId;
  final String code;
  final bool isDisabled;
  final String ruleType; // percentage | fixed
  final int value;
  final String description;
  final int usageCount;
  final int? usageLimit;
  final DateTime? endsAt;
}
