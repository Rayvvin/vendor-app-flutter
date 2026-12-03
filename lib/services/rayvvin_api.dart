import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import '../core/uk_constants.dart';
import '../models/merchant_models.dart';

class ApiCallResult {
  const ApiCallResult({
    required this.ok,
    required this.statusCode,
    this.data,
    this.error,
  });

  final bool ok;
  final int statusCode;
  final dynamic data;
  final String? error;
}

class RayvvinApi {
  RayvvinApi._();
  static final RayvvinApi instance = RayvvinApi._();

  static const String _prefMedusaJwtKey = 'rayvvin_flutter_medusa_jwt';

  final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 15),
      sendTimeout: const Duration(seconds: 12),
      validateStatus: (_) => true,
    ),
  );

  final Uuid _uuid = const Uuid();

  SupabaseClient get sb => Supabase.instance.client;

  Future<String> getMedusaBaseUrl() async {
    return RayvvinConfig.defaultMedusaBaseUrl.replaceAll(RegExp(r'/+$'), '');
  }

  Future<void> clearMedusaJwt() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefMedusaJwtKey);
  }

  Future<ApiCallResult> medusaRequest(
    String endpoint, {
    String method = 'GET',
    Map<String, dynamic>? body,
    String? userId,
    String? email,
    String? storeId,
  }) async {
    final baseUrl = await getMedusaBaseUrl();
    final cleanEndpoint = endpoint.startsWith('/') ? endpoint : '/$endpoint';
    final url = '$baseUrl$cleanEndpoint';

    final prefs = await SharedPreferences.getInstance();
    final medusaJwt = prefs.getString(_prefMedusaJwtKey);
    final sbToken = sb.auth.currentSession?.accessToken;

    final headers = <String, dynamic>{
      'Content-Type': 'application/json',
    };
    if (medusaJwt != null && medusaJwt.isNotEmpty) {
      headers['Authorization'] = 'Bearer $medusaJwt';
    }
    if (sbToken != null && sbToken.isNotEmpty) {
      headers['sb-access-token'] = sbToken;
    }

    try {
      final response = await _dio.request(
        url,
        data: body,
        options: Options(method: method, headers: headers),
      );
      final status = response.statusCode ?? 0;
      final ok = status >= 200 && status < 300;
      String? errMsg;
      if (!ok) {
        if (response.data is Map) {
          errMsg = (response.data['message'] ?? response.data['error'])?.toString();
        }
        errMsg ??= 'HTTP $status';
      }
      return ApiCallResult(
        ok: ok,
        statusCode: status,
        data: response.data,
        error: errMsg,
      );
    } catch (_) {
      return const ApiCallResult(
        ok: false,
        statusCode: 0,
        error: 'Unable to connect right now. Check your internet connection and try again.',
      );
    }
  }

  Future<void> tryMedusaLogin(String email, String password) async {
    try {
      final res = await medusaRequest(
        '/admin/auth/token',
        method: 'POST',
        body: {'email': email, 'password': password},
      );
      if (res.ok && res.data is Map && res.data['access_token'] != null) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_prefMedusaJwtKey, res.data['access_token'].toString());
      }
    } catch (_) {}
  }

  /* ── Identity Resolution ─────────────────────────────────────────────── */
  Future<MerchantIdentity> resolveIdentity(User authUser) async {
    final email = (authUser.email ?? '').trim().toLowerCase();

    Map<String, dynamic>? medusaUser;
    Map<String, dynamic>? sbProfile;

    if (email.isNotEmpty) {
      final uRes = await sb
          .from('user')
          .select('*')
          .ilike('email', email)
          .isFilter('deleted_at', null)
          .maybeSingle();
      medusaUser = uRes;

      final pRes = await sb
          .from('users')
          .select('*')
          .ilike('email', email)
          .maybeSingle();
      sbProfile = pRes;
    }

    final dbMeta = (medusaUser?['metadata'] is Map)
        ? Map<String, dynamic>.from(medusaUser!['metadata'] as Map)
        : <String, dynamic>{};
    final authMeta = authUser.userMetadata ?? <String, dynamic>{};
    final mergedMeta = <String, dynamic>{...authMeta, ...dbMeta};

    ShopRecord? shop;
    final storeCandidate = (medusaUser?['store_id'] ??
            dbMeta['store_id'] ??
            mergedMeta['store_id'])
        ?.toString();

    if (storeCandidate != null && storeCandidate.isNotEmpty) {
      final st = await sb
          .from('store')
          .select('*')
          .eq('id', storeCandidate)
          .maybeSingle();
      if (st != null) shop = ShopRecord.fromMap(st);
    } else if (medusaUser?['id'] != null) {
      final owned = await sb
          .from('store')
          .select('*')
          .contains('metadata', {'vendor_user_id': medusaUser!['id']})
          .limit(1);
      if (owned.isNotEmpty) shop = ShopRecord.fromMap(owned.first);
    }

    String? walletId = medusaUser?['wallet_id']?.toString();
    if ((walletId == null || walletId.isEmpty) && medusaUser?['id'] != null) {
      final wRow = await sb
          .from('wallet')
          .select('id')
          .eq('user_id', medusaUser!['id'])
          .maybeSingle();
      walletId = wRow?['id']?.toString();
    }

    final firstName = extractSafeString(
      medusaUser?['first_name'] ??
          sbProfile?['first_name'] ??
          mergedMeta['first_name'] ??
          (shop != null ? shop.name.split(' ').first : email.split('@').first),
    );
    final lastName = extractSafeString(
      medusaUser?['last_name'] ?? sbProfile?['last_name'] ?? mergedMeta['last_name'],
    );
    final phone = extractSafeString(
      mergedMeta['phone'] ?? sbProfile?['phone'] ?? shop?.phone,
    );

    return MerchantIdentity(
      authUserId: authUser.id,
      medusaUserId: medusaUser?['id']?.toString(),
      email: email,
      firstName: firstName.isEmpty ? 'Merchant' : firstName,
      lastName: lastName,
      phone: phone,
      role: (medusaUser?['role']?.toString() ?? 'member').toLowerCase(),
      shop: shop,
      walletId: walletId,
      metadata: mergedMeta,
    );
  }

  /* ── Auth & UK Shop Registration ─────────────────────────────────────── */
  Future<void> signIn(String email, String password) async {
    final cleanEmail = email.trim().toLowerCase();
    try {
      await sb.auth.signInWithPassword(email: cleanEmail, password: password);
    } on AuthException catch (e) {
      if (e.message.toLowerCase().contains('confirm')) {
        final rescue = await medusaRequest(
          '/admin/vendor/onboarding/provision-auth',
          method: 'POST',
          body: {'email': cleanEmail, 'password': password},
        );
        if (rescue.ok) {
          await sb.auth.signInWithPassword(email: cleanEmail, password: password);
        } else {
          rethrow;
        }
      } else {
        rethrow;
      }
    }
    tryMedusaLogin(cleanEmail, password);
  }

  Future<bool> checkEmailAvailable(String email) async {
    final cleanEmail = email.trim().toLowerCase();
    final apiRes = await medusaRequest(
      '/admin/vendor/onboarding/check',
      method: 'POST',
      body: {'email': cleanEmail},
    );
    if (apiRes.ok && apiRes.data is Map) {
      return apiRes.data['available'] != false;
    }
    final existing = await sb
        .from('user')
        .select('id')
        .ilike('email', cleanEmail)
        .isFilter('deleted_at', null)
        .maybeSingle();
    return existing == null;
  }

  Future<String> registerUkShop({
    required String email,
    required String password,
    required String firstName,
    required String lastName,
    required String phone,
    required String shopName,
    required String specialty,
    required String address,
    required String city,
    required String postcode,
    required String foodHygieneRating,
    required List<String> deliveryModes,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    final cleanPostcode = formatUkPostcode(postcode);

    final apiRes = await medusaRequest(
      '/admin/vendor/onboarding/register',
      method: 'POST',
      body: {
        'email': cleanEmail,
        'password': password,
        'firstName': firstName.trim(),
        'lastName': lastName.trim(),
        'phone': phone.trim(),
        'shopName': shopName.trim(),
        'specialty': specialty,
        'address': address.trim(),
        'city': city.trim(),
        'postcode': cleanPostcode,
        'foodHygieneRating': foodHygieneRating,
        'deliveryModes': deliveryModes.isEmpty
            ? ['uk_courier', 'click_collect']
            : deliveryModes,
      },
    );

    if (apiRes.ok) {
      await sb.auth.signInWithPassword(email: cleanEmail, password: password);
      tryMedusaLogin(cleanEmail, password);
      return '${shopName.trim()} is live on Rayvvin UK!';
    }

    if (apiRes.statusCode >= 400 && apiRes.statusCode < 500) {
      throw Exception(apiRes.error ?? 'Registration rejected.');
    }

    // Direct Supabase fallback if Medusa backend is offline
    final authRes = await sb.auth.signUp(
      email: cleanEmail,
      password: password,
      data: {
        'first_name': firstName.trim(),
        'last_name': lastName.trim(),
        'phone': phone.trim(),
        'store_name': shopName.trim(),
        'country': 'gb',
        'account_type': 'vendor',
      },
    );

    final nowIso = DateTime.now().toUtc().toIso8601String();
    final storeId = generateMedusaId('store');
    final userId = generateMedusaId('usr');
    final walletId = _uuid.v4();

    await sb.from('store').insert({
      'id': storeId,
      'name': shopName.trim(),
      'default_currency_code': 'gbp',
      'default_sales_channel_id': RayvvinConfig.defaultSalesChannelId,
      'metadata': {
        'country_code': 'gb',
        'country': 'United Kingdom',
        'address': address.trim(),
        'city': city.trim(),
        'postcode': cleanPostcode,
        'phone': phone.trim(),
        'specialty': specialty,
        'food_hygiene_rating': foodHygieneRating,
        'delivery_modes': deliveryModes,
        'trading_status': 'open',
        'vendor_user_id': userId,
        'opening_hours': kDefaultOpeningHours,
      },
      'created_at': nowIso,
      'updated_at': nowIso,
    });

    await sb.from('store_currencies').upsert(
      {'store_id': storeId, 'currency_code': 'gbp'},
      onConflict: 'store_id,currency_code',
    );

    await sb.from('user').insert({
      'id': userId,
      'email': cleanEmail,
      'first_name': firstName.trim(),
      'last_name': lastName.trim(),
      'role': 'member',
      'store_id': storeId,
      'wallet_id': walletId,
      'metadata': {
        'phone': phone.trim(),
        'businessName': shopName.trim(),
        'city': city.trim(),
        'postcode': cleanPostcode,
        'country': 'gb',
      },
      'created_at': nowIso,
      'updated_at': nowIso,
    });

    await sb.from('wallet').insert({
      'id': walletId,
      'user_id': userId,
      'total_balance': {'gbp': 0},
    });
    await sb.from('wallet_account').insert({
      'wallet_id': walletId,
      'currency': 'gbp',
      'balance': 0,
    });

    if (authRes.session != null) {
      return '${shopName.trim()} created!';
    }
    return 'Shop created! Check your inbox to confirm your email, then sign in.';
  }

  /* ── Media Upload to Rayvvin Bucket ──────────────────────────────────── */
  Future<String> uploadImageBytes(
    Uint8List bytes,
    String fileName, {
    String folder = 'products',
  }) async {
    final ext = fileName.contains('.')
        ? fileName.split('.').last.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '')
        : 'jpg';
    final safeExt = ext.isEmpty || ext.length > 5 ? 'jpg' : ext;
    final mime = safeExt == 'png'
        ? 'image/png'
        : safeExt == 'webp'
            ? 'image/webp'
            : 'image/jpeg';
    final path =
        '$folder/${DateTime.now().millisecondsSinceEpoch}-${_uuid.v4().substring(0, 8)}.$safeExt';

    await sb.storage.from(RayvvinConfig.mediaBucket).uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(contentType: mime, upsert: true),
        );
    return sb.storage.from(RayvvinConfig.mediaBucket).getPublicUrl(path);
  }

  /* ── Storefront Bindings ─────────────────────────────────────────────── */
  Future<void> ensureStorefrontBindings(String productId, String? storeId) async {
    try {
      String channelId = RayvvinConfig.defaultSalesChannelId;
      final sc = await sb
          .from('sales_channel')
          .select('id')
          .eq('id', channelId)
          .maybeSingle();
      if (sc == null) {
        final any = await sb
            .from('sales_channel')
            .select('id')
            .isFilter('deleted_at', null)
            .limit(1);
        if (any.isNotEmpty) channelId = any.first['id'].toString();
      }
      await sb.from('product_sales_channel').upsert(
        {'product_id': productId, 'sales_channel_id': channelId},
        onConflict: 'product_id,sales_channel_id',
        ignoreDuplicates: true,
      );
      if (storeId != null && storeId.isNotEmpty) {
        await sb
            .from('store')
            .update({'default_sales_channel_id': channelId})
            .eq('id', storeId)
            .isFilter('default_sales_channel_id', null);
      }
      final sp = await sb
          .from('shipping_profile')
          .select('id')
          .eq('type', 'default')
          .limit(1);
      if (sp.isNotEmpty) {
        await sb.from('product_shipping_profile').upsert(
          {'product_id': productId, 'profile_id': sp.first['id']},
          onConflict: 'profile_id,product_id',
          ignoreDuplicates: true,
        );
      }
    } catch (_) {}
  }

  /* ── Catalogue Queries & Mutations ───────────────────────────────────── */
  Future<List<CategoryRecord>> fetchCategories() async {
    final rows = await sb.from('product_category').select('id, name').order('name');
    return rows
        .map<CategoryRecord>(
          (r) => CategoryRecord(id: r['id'].toString(), name: r['name'].toString()),
        )
        .toList();
  }

  Future<List<ProductRecord>> fetchShopProducts(String storeId) async {
    final pRows = await sb
        .from('product')
        .select('*')
        .eq('store_id', storeId)
        .isFilter('deleted_at', null)
        .order('created_at', ascending: false)
        .limit(200);

    if (pRows.isEmpty) return [];

    final pIds = pRows.map<String>((p) => p['id'].toString()).toList();
    final cats = await fetchCategories();
    final catMap = {for (final c in cats) c.id: c};

    final varRows = await sb
        .from('product_variant')
        .select('id, title, product_id, sku, inventory_quantity, allow_backorder')
        .inFilter('product_id', pIds)
        .isFilter('deleted_at', null);

    final catLinks = await sb
        .from('product_category_product')
        .select('product_id, product_category_id')
        .inFilter('product_id', pIds);

    final scLinks = await sb
        .from('product_sales_channel')
        .select('product_id')
        .inFilter('product_id', pIds);

    final vIds = varRows.map<String>((v) => v['id'].toString()).toList();
    final priceByVar = <String, Map<String, dynamic>>{};

    if (vIds.isNotEmpty) {
      final joins = await sb
          .from('product_variant_money_amount')
          .select('variant_id, money_amount_id')
          .inFilter('variant_id', vIds)
          .isFilter('deleted_at', null);

      final maIds = joins
          .map<String?>((j) => j['money_amount_id']?.toString())
          .whereType<String>()
          .toSet()
          .toList();

      if (maIds.isNotEmpty) {
        final mas = await sb
            .from('money_amount')
            .select('id, currency_code, amount')
            .inFilter('id', maIds)
            .isFilter('deleted_at', null);
        final maById = {for (final m in mas) m['id'].toString(): m};

        for (final j in joins) {
          final vid = j['variant_id'].toString();
          final ma = maById[j['money_amount_id']?.toString()];
          if (ma == null) continue;
          final isGbp = (ma['currency_code']?.toString() ?? '').toLowerCase() == 'gbp';
          if (isGbp || !priceByVar.containsKey(vid)) {
            priceByVar[vid] = ma;
          }
        }
      }
    }

    final scSet = scLinks.map<String>((r) => r['product_id'].toString()).toSet();
    final varsByProd = <String, List<VariantRecord>>{};
    for (final v in varRows) {
      final pid = v['product_id'].toString();
      final vid = v['id'].toString();
      final ma = priceByVar[vid];
      varsByProd.putIfAbsent(pid, () => []).add(
            VariantRecord(
              id: vid,
              title: v['title']?.toString() ?? 'Standard Pack',
              sku: v['sku']?.toString(),
              inventoryQuantity: (v['inventory_quantity'] as num?)?.toInt() ?? 0,
              allowBackorder: v['allow_backorder'] == true,
              pricePence: (ma?['amount'] as num?)?.toInt() ?? 0,
              currencyCode: (ma?['currency_code']?.toString() ?? 'gbp').toLowerCase(),
              priceId: ma?['id']?.toString(),
            ),
          );
    }

    final catsByProd = <String, List<CategoryRecord>>{};
    for (final link in catLinks) {
      final pid = link['product_id'].toString();
      final c = catMap[link['product_category_id']?.toString()];
      if (c != null) catsByProd.putIfAbsent(pid, () => []).add(c);
    }

    return pRows.map<ProductRecord>((p) {
      final pid = p['id'].toString();
      final meta = p['metadata'] is Map
          ? Map<String, dynamic>.from(p['metadata'] as Map)
          : <String, dynamic>{};
      return ProductRecord(
        id: pid,
        title: p['title']?.toString() ?? 'Untitled',
        subtitle: p['subtitle']?.toString(),
        description: p['description']?.toString(),
        handle: p['handle']?.toString(),
        status: p['status']?.toString() ?? 'draft',
        thumbnail: p['thumbnail']?.toString(),
        storeId: p['store_id']?.toString(),
        originCountry: p['origin_country']?.toString(),
        weightGrams: (p['weight'] as num?)?.toInt(),
        metadata: meta,
        variants: varsByProd[pid] ?? [],
        categories: catsByProd[pid] ?? [],
        hasSalesChannel: scSet.contains(pid),
        createdAt: DateTime.tryParse(p['created_at']?.toString() ?? ''),
      );
    }).toList();
  }

  Future<void> updateVariantStock(String variantId, int nextQty) async {
    await sb.from('product_variant').update({
      'inventory_quantity': nextQty < 0 ? 0 : nextQty,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', variantId);
  }

  Future<void> saveProduct({
    required String? existingId,
    required String storeId,
    required String title,
    required String subtitle,
    required String description,
    required String status,
    required String originCountry,
    required int? weightGrams,
    required String? thumbnail,
    required List<String> galleryUrls,
    required List<String> categoryIds,
    required Map<String, dynamic> metadata,
    required List<VariantRecord> variants,
    required List<String> removedVariantIds,
  }) async {
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final isNew = existingId == null;
    final prodId = existingId ?? generateMedusaId('prod');
    final slug = title
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    final handle = '$slug-${_uuid.v4().substring(0, 4)}';
    final primaryThumb = (thumbnail != null && thumbnail.isNotEmpty)
        ? thumbnail
        : (galleryUrls.isNotEmpty ? galleryUrls.first : null);

    final payload = {
      'title': title.trim(),
      'subtitle': subtitle.trim().isEmpty ? null : subtitle.trim(),
      'description': description.trim().isEmpty ? null : description.trim(),
      'status': status,
      'thumbnail': primaryThumb,
      'store_id': storeId,
      'origin_country': originCountry,
      'weight': weightGrams,
      'discountable': true,
      'metadata': metadata,
      'updated_at': nowIso,
    };

    if (isNew) {
      await sb.from('product').insert({
        'id': prodId,
        'handle': handle,
        ...payload,
        'created_at': nowIso,
      });
    } else {
      await sb.from('product').update(payload).eq('id', prodId);
    }

    // Categories
    await sb.from('product_category_product').delete().eq('product_id', prodId);
    if (categoryIds.isNotEmpty) {
      await sb.from('product_category_product').insert(
        categoryIds
            .map((cid) => {'product_id': prodId, 'product_category_id': cid})
            .toList(),
      );
    }

    // Gallery images
    final allUrls = <String>{
      if (primaryThumb != null) primaryThumb,
      ...galleryUrls.where((u) => u.trim().isNotEmpty),
    }.toList();
    await sb.from('product_images').delete().eq('product_id', prodId);
    for (final url in allUrls) {
      final imgId = generateMedusaId('img');
      await sb.from('image').insert({
        'id': imgId,
        'url': url,
        'created_at': nowIso,
        'updated_at': nowIso,
      });
      await sb.from('product_images').insert({
        'product_id': prodId,
        'image_id': imgId,
      });
    }

    if (removedVariantIds.isNotEmpty) {
      await sb
          .from('product_variant')
          .update({'deleted_at': nowIso})
          .inFilter('id', removedVariantIds);
    }

    for (int i = 0; i < variants.length; i++) {
      final v = variants[i];
      final vPayload = {
        'title': v.title.trim().isEmpty ? 'Standard Pack' : v.title.trim(),
        'product_id': prodId,
        'sku': (v.sku ?? '').trim().isEmpty ? null : v.sku!.trim(),
        'inventory_quantity': v.inventoryQuantity < 0 ? 0 : v.inventoryQuantity,
        'allow_backorder': v.allowBackorder,
        'manage_inventory': true,
        'variant_rank': i,
        'updated_at': nowIso,
      };
      if (v.isNew) {
        await sb.from('product_variant').insert({
          'id': v.id,
          ...vPayload,
          'created_at': nowIso,
        });
      } else {
        await sb.from('product_variant').update(vPayload).eq('id', v.id);
      }

      if (v.priceId != null && v.priceId!.isNotEmpty) {
        await sb.from('money_amount').update({
          'amount': v.pricePence,
          'currency_code': 'gbp',
          'updated_at': nowIso,
        }).eq('id', v.priceId!);
      } else {
        final maId = generateMedusaId('ma');
        final pvmaId = generateMedusaId('pvma');
        await sb.from('money_amount').insert({
          'id': maId,
          'currency_code': 'gbp',
          'amount': v.pricePence,
          'created_at': nowIso,
          'updated_at': nowIso,
        });
        await sb.from('product_variant_money_amount').insert({
          'id': pvmaId,
          'variant_id': v.id,
          'money_amount_id': maId,
          'created_at': nowIso,
          'updated_at': nowIso,
        });
      }
    }

    await ensureStorefrontBindings(prodId, storeId);
  }

  /* ── Orders & UK Courier Dispatch (with PayHelp & Crypto valuation) ──── */
  int _extractMetaAmountPence(Map<String, dynamic> meta) {
    final directMinor = meta['amount_pence'] ?? meta['total_minor'] ?? meta['amount_minor'];
    if (directMinor is num && directMinor > 0) return directMinor.round();

    for (final k in ['amount_gbp', 'total_gbp', 'gbp_amount', 'amount_usd', 'total', 'amount']) {
      final raw = meta[k];
      final numVal = raw is num ? raw.toDouble() : double.tryParse(raw?.toString() ?? '');
      if (numVal != null && numVal > 0) {
        // Distinguish major (£42.50) vs minor if clearly already in major pounds
        return (numVal * 100).round();
      }
    }
    return 0;
  }

  String? _resolveRailLabel(String? providerId, Map<String, dynamic> meta) {
    final p = (providerId ?? '').toLowerCase();
    final method = extractSafeString(
      meta['payment_method'] ?? meta['payment_rail'] ?? meta['provider'] ?? meta['gateway'],
    ).toLowerCase();
    final coin = extractSafeString(meta['crypto_currency'] ?? meta['coin'] ?? meta['currency2']).toUpperCase();
    if (p.contains('coinpayments') ||
        p.contains('crypto') ||
        method.contains('crypto') ||
        method.contains('coinpayments') ||
        extractSafeString(meta['tx_hash']).isNotEmpty ||
        extractSafeString(meta['deposit_address']).isNotEmpty) {
      return coin.isNotEmpty ? 'Crypto · $coin' : 'Crypto';
    }
    if (p.contains('payhelp') || method.contains('payhelp')) {
      return 'PayHelp';
    }
    if (p.contains('stripe') || method.contains('stripe') || method.contains('card')) {
      return 'Card';
    }
    if (p.contains('paypal') || method.contains('paypal')) {
      return 'PayPal';
    }
    if (p.contains('paystack') || method.contains('paystack')) {
      return 'Paystack';
    }
    return null;
  }

  Future<List<OrderRecord>> fetchShopOrders(String storeId) async {
    final rows = await sb
        .from('order')
        .select('*')
        .eq('store_id', storeId)
        .order('created_at', ascending: false)
        .limit(180);

    final orders = rows.map<OrderRecord>((r) => OrderRecord.fromMap(r)).toList();
    if (orders.isEmpty) return orders;

    final oIds = orders.map((o) => o.id).toList();
    final cartIds = orders
        .map((o) => o.cartId)
        .whereType<String>()
        .where((c) => c.isNotEmpty)
        .toSet()
        .toList();
    final addrIds = orders
        .map((o) => o.shippingAddressId)
        .whereType<String>()
        .toSet()
        .toList();

    final liRows = await sb
        .from('line_item')
        .select('order_id, cart_id, unit_price, quantity')
        .inFilter('order_id', oIds);

    final sums = <String, List<int>>{};
    for (final li in liRows) {
      final oid = li['order_id']?.toString();
      if (oid == null || oid.isEmpty) continue;
      final price = (li['unit_price'] as num?)?.toInt() ?? 0;
      final qty = (li['quantity'] as num?)?.toInt() ?? 1;
      final prev = sums[oid] ?? [0, 0];
      sums[oid] = [prev[0] + price * qty, prev[1] + qty];
    }

    // Fallback: line_items linked only by cart_id (common in PayHelp / Crypto checkouts)
    final cartSums = <String, List<int>>{};
    if (cartIds.isNotEmpty) {
      try {
        final cliRows = await sb
            .from('line_item')
            .select('cart_id, unit_price, quantity')
            .inFilter('cart_id', cartIds);
        for (final li in cliRows) {
          final cid = li['cart_id']?.toString();
          if (cid == null || cid.isEmpty) continue;
          final price = (li['unit_price'] as num?)?.toInt() ?? 0;
          final qty = (li['quantity'] as num?)?.toInt() ?? 1;
          final prev = cartSums[cid] ?? [0, 0];
          cartSums[cid] = [prev[0] + price * qty, prev[1] + qty];
        }
      } catch (_) {}
    }

    // Query payment table for real captured amounts & provider rails (PayHelp / CoinPayments / Stripe)
    final payByOrder = <String, Map<String, dynamic>>{};
    final payByCart = <String, Map<String, dynamic>>{};
    try {
      final pRows = await sb
          .from('payment')
          .select('order_id, cart_id, amount, currency_code, provider_id, data, captured_at')
          .inFilter('order_id', oIds);
      for (final p in pRows) {
        final oid = p['order_id']?.toString();
        if (oid != null && oid.isNotEmpty) {
          payByOrder[oid] = p;
        }
      }
      if (cartIds.isNotEmpty) {
        final cpRows = await sb
            .from('payment')
            .select('order_id, cart_id, amount, currency_code, provider_id, data, captured_at')
            .inFilter('cart_id', cartIds);
        for (final p in cpRows) {
          final cid = p['cart_id']?.toString();
          if (cid != null && cid.isNotEmpty) {
            payByCart[cid] = p;
          }
        }
      }
    } catch (_) {}

    final addrMap = <String, Map<String, dynamic>>{};
    if (addrIds.isNotEmpty) {
      final aRows = await sb
          .from('address')
          .select('id, city, postal_code')
          .inFilter('id', addrIds);
      for (final a in aRows) {
        addrMap[a['id'].toString()] = a;
      }
    }

    for (final o in orders) {
      final s = sums[o.id] ?? (o.cartId != null ? cartSums[o.cartId!] : null);
      final pay = payByOrder[o.id] ?? (o.cartId != null ? payByCart[o.cartId!] : null);
      final payAmt = (pay?['amount'] as num?)?.toInt() ?? 0;
      final payData = pay?['data'] is Map
          ? Map<String, dynamic>.from(pay!['data'] as Map)
          : <String, dynamic>{};
      final combinedMeta = <String, dynamic>{...payData, ...o.metadata};
      final metaAmt = _extractMetaAmountPence(combinedMeta);

      int resolvedTotal = s?[0] ?? 0;
      if (resolvedTotal <= 0 && payAmt > 0) resolvedTotal = payAmt;
      if (resolvedTotal <= 0 && metaAmt > 0) resolvedTotal = metaAmt;

      o.totalPence = resolvedTotal;
      o.itemsCount = (s?[1] ?? 0) > 0 ? s![1] : (resolvedTotal > 0 ? 1 : 0);
      o.paymentRailLabel = _resolveRailLabel(pay?['provider_id']?.toString(), combinedMeta);
      if (pay?['captured_at'] != null && o.paymentStatus == 'awaiting') {
        o.paymentStatus = 'captured';
      }

      final a = o.shippingAddressId != null ? addrMap[o.shippingAddressId!] : null;
      o.shippingCity = a?['city']?.toString();
      o.shippingPostcode = a?['postal_code']?.toString();
    }

    return orders;
  }

  Future<Map<String, dynamic>> fetchOrderDetail(String orderId) async {
    final ordRow = await sb.from('order').select('*').eq('id', orderId).single();
    final order = OrderRecord.fromMap(ordRow);

    var liRows = await sb.from('line_item').select('*').eq('order_id', orderId);
    if (liRows.isEmpty && order.cartId != null && order.cartId!.isNotEmpty) {
      try {
        liRows = await sb.from('line_item').select('*').eq('cart_id', order.cartId!);
      } catch (_) {}
    }

    final items = liRows
        .map<OrderLineItem>(
          (li) => OrderLineItem(
            id: li['id'].toString(),
            title: li['title']?.toString() ?? 'Item',
            description: li['description']?.toString(),
            thumbnail: li['thumbnail']?.toString(),
            unitPricePence: (li['unit_price'] as num?)?.toInt() ?? 0,
            quantity: (li['quantity'] as num?)?.toInt() ?? 1,
            fulfilledQuantity: (li['fulfilled_quantity'] as num?)?.toInt() ?? 0,
          ),
        )
        .toList();

    Map<String, dynamic>? payRow;
    try {
      payRow = await sb
          .from('payment')
          .select('amount, currency_code, provider_id, data, captured_at')
          .eq('order_id', orderId)
          .maybeSingle();
      if (payRow == null && order.cartId != null && order.cartId!.isNotEmpty) {
        payRow = await sb
            .from('payment')
            .select('amount, currency_code, provider_id, data, captured_at')
            .eq('cart_id', order.cartId!)
            .maybeSingle();
      }
    } catch (_) {}

    UkAddressRecord? shippingAddr;
    if (order.shippingAddressId != null && order.shippingAddressId!.isNotEmpty) {
      final aRow = await sb
          .from('address')
          .select('*')
          .eq('id', order.shippingAddressId!)
          .maybeSingle();
      if (aRow != null) shippingAddr = UkAddressRecord.fromMap(aRow);
    }

    final fulRows = await sb
        .from('fulfillment')
        .select('*')
        .eq('order_id', orderId)
        .order('created_at', ascending: false);

    final fulIds = fulRows.map<String>((f) => f['id'].toString()).toList();
    final tlByFul = <String, Map<String, dynamic>>{};
    if (fulIds.isNotEmpty) {
      final tlRows = await sb
          .from('tracking_link')
          .select('fulfillment_id, tracking_number, url')
          .inFilter('fulfillment_id', fulIds);
      for (final t in tlRows) {
        tlByFul.putIfAbsent(t['fulfillment_id'].toString(), () => t);
      }
    }

    final fulfillments = fulRows.map<FulfillmentRecord>((f) {
      final meta = f['metadata'] is Map
          ? Map<String, dynamic>.from(f['metadata'] as Map)
          : <String, dynamic>{};
      final tl = tlByFul[f['id'].toString()];
      return FulfillmentRecord(
        id: f['id'].toString(),
        orderId: orderId,
        carrier: extractSafeString(meta['carrier']).isEmpty
            ? 'UK Courier'
            : extractSafeString(meta['carrier']),
        trackingNumber: extractSafeString(meta['tracking_number']).isNotEmpty
            ? extractSafeString(meta['tracking_number'])
            : extractSafeString(tl?['tracking_number']),
        trackingUrl: extractSafeString(meta['tracking_url']).isNotEmpty
            ? extractSafeString(meta['tracking_url'])
            : extractSafeString(tl?['url']),
        dispatchMode: extractSafeString(meta['dispatch_mode']).isEmpty
            ? 'uk_courier'
            : extractSafeString(meta['dispatch_mode']),
        notes: extractSafeString(meta['notes']),
        shippedAt: DateTime.tryParse(f['shipped_at']?.toString() ?? ''),
        createdAt: DateTime.tryParse(f['created_at']?.toString() ?? '') ?? DateTime.now(),
      );
    }).toList();

    final noteRows = await sb
        .from('note')
        .select('id, value, created_at')
        .eq('resource_id', orderId)
        .order('created_at', ascending: false);
    final notes = noteRows
        .map<OrderNoteRecord>(
          (n) => OrderNoteRecord(
            id: n['id'].toString(),
            value: n['value']?.toString() ?? '',
            createdAt: DateTime.tryParse(n['created_at']?.toString() ?? '') ?? DateTime.now(),
          ),
        )
        .toList();

    final itemsTotal = items.fold<int>(0, (sum, i) => sum + i.lineTotalPence);
    final payAmt = (payRow?['amount'] as num?)?.toInt() ?? 0;
    final payData = payRow?['data'] is Map
        ? Map<String, dynamic>.from(payRow!['data'] as Map)
        : <String, dynamic>{};
    final combinedMeta = <String, dynamic>{...payData, ...order.metadata};
    final metaAmt = _extractMetaAmountPence(combinedMeta);

    order.totalPence = itemsTotal > 0 ? itemsTotal : (payAmt > 0 ? payAmt : metaAmt);
    order.itemsCount = items.fold(0, (sum, i) => sum + i.quantity);
    order.paymentRailLabel = _resolveRailLabel(payRow?['provider_id']?.toString(), combinedMeta);
    if (payRow?['captured_at'] != null && order.paymentStatus == 'awaiting') {
      order.paymentStatus = 'captured';
    }

    return {
      'order': order,
      'items': items,
      'address': shippingAddr,
      'fulfillments': fulfillments,
      'notes': notes,
    };
  }

  Future<void> dispatchOrderUk({
    required MerchantIdentity identity,
    required String orderId,
    required UkCourierOption courier,
    required String trackingNumber,
    required String notes,
    required bool notifyCustomer,
  }) async {
    final cleanTrack = trackingNumber.trim();
    final trackUrl = cleanTrack.isNotEmpty ? courier.buildUrl(cleanTrack) : '';

    final apiRes = await medusaRequest(
      '/admin/vendor/orders/$orderId/dispatch',
      method: 'POST',
      userId: identity.medusaUserId,
      email: identity.email,
      storeId: identity.storeId,
      body: {
        'carrier': courier.label,
        'tracking_number': cleanTrack,
        'tracking_url': trackUrl,
        'dispatch_mode': courier.mode,
        'notes': notes.trim(),
        'notify_customer': notifyCustomer,
      },
    );

    if (apiRes.ok) return;

    // Fallback directly to Supabase if Medusa backend is offline
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final fulId = generateMedusaId('ful');
    await sb.from('fulfillment').insert({
      'id': fulId,
      'order_id': orderId,
      'provider_id': 'custom-fulfillment-manual',
      'shipped_at': nowIso,
      'data': {},
      'metadata': {
        'carrier': courier.label,
        'tracking_number': cleanTrack,
        'tracking_url': trackUrl,
        'dispatch_mode': courier.mode,
        'notes': notes.trim(),
      },
      'created_at': nowIso,
      'updated_at': nowIso,
    });
    if (cleanTrack.isNotEmpty) {
      await sb.from('tracking_link').insert({
        'id': generateMedusaId('tlink'),
        'url': trackUrl.isEmpty ? null : trackUrl,
        'tracking_number': cleanTrack,
        'fulfillment_id': fulId,
        'created_at': nowIso,
        'updated_at': nowIso,
      });
    }
    await sb.from('order').update({
      'fulfillment_status': 'shipped',
      'updated_at': nowIso,
    }).eq('id', orderId);
  }

  /* ── GBP Treasury & UK Bank Payouts ──────────────────────────────────── */
  Future<Map<String, dynamic>> fetchTreasury(MerchantIdentity identity) async {
    final userId = identity.medusaUserId ?? identity.authUserId;
    final storeId = identity.storeId ?? userId;

    String? walletId = identity.walletId;
    if ((walletId == null || walletId.isEmpty) && identity.medusaUserId != null) {
      final w = await sb
          .from('wallet')
          .select('id')
          .eq('user_id', identity.medusaUserId!)
          .maybeSingle();
      if (w != null) {
        walletId = w['id'].toString();
      } else {
        final newWid = _uuid.v4();
        await sb.from('wallet').insert({
          'id': newWid,
          'user_id': identity.medusaUserId!,
          'total_balance': {'gbp': 0},
        });
        await sb.from('wallet_account').insert({
          'wallet_id': newWid,
          'currency': 'gbp',
          'balance': 0,
        });
        walletId = newWid;
      }
    }

    final accounts = <WalletAccountRecord>[];
    if (walletId != null && walletId.isNotEmpty) {
      final aRows = await sb.from('wallet_account').select('*').eq('wallet_id', walletId);
      for (final a in aRows) {
        final nums = a['account_numbers'];
        accounts.add(
          WalletAccountRecord(
            id: a['id'].toString(),
            walletId: walletId,
            currency: (a['currency']?.toString() ?? 'gbp').toLowerCase(),
            balance: double.tryParse(a['balance']?.toString() ?? '0') ?? 0,
            accountNumber: (nums is List && nums.isNotEmpty) ? nums.first.toString() : null,
          ),
        );
      }
    }

    final txns = <WalletTransactionRecord>[];
    if (accounts.isNotEmpty) {
      final accCurrencyMap = {for (final a in accounts) a.id: a.currency};
      final tRows = await sb
          .from('wallet_account_transaction')
          .select('*')
          .inFilter('wallet_account_id', accounts.map((a) => a.id).toList())
          .order('created_at', ascending: false)
          .limit(120);
      for (final t in tRows) {
        final meta = t['metadata'] is Map
            ? Map<String, dynamic>.from(t['metadata'] as Map)
            : <String, dynamic>{};
        final cur = (accCurrencyMap[t['wallet_account_id']?.toString()] ??
                meta['currency']?.toString() ??
                'gbp')
            .toLowerCase();
        txns.add(
          WalletTransactionRecord(
            id: t['id'].toString(),
            transactionId: t['transaction_id']?.toString() ?? '',
            amount: double.tryParse(t['amount']?.toString() ?? '0') ?? 0,
            currency: cur,
            type: t['type']?.toString() ?? 'credit',
            status: t['status']?.toString() ?? 'pending',
            metadata: meta,
            createdAt: DateTime.tryParse(t['created_at']?.toString() ?? '') ?? DateTime.now(),
          ),
        );
      }
    }

    final bankRows = await sb
        .from('vendor_bank_account')
        .select('*')
        .or('user_id.eq.$userId,store_id.eq.$storeId')
        .order('updated_at', ascending: false)
        .limit(1);

    final payoutRows = await sb
        .from('vendor_payout')
        .select('*')
        .or('user_id.eq.$userId,store_id.eq.$storeId')
        .order('created_at', ascending: false)
        .limit(80);

    return {
      'accounts': accounts,
      'transactions': txns,
      'bankAccount':
          bankRows.isNotEmpty ? UkBankAccountRecord.fromMap(bankRows.first) : null,
      'payouts': payoutRows.map<PayoutRecord>((p) => PayoutRecord.fromMap(p)).toList(),
    };
  }

  Future<ApiCallResult> sendVendorOtp({
    required MerchantIdentity identity,
    required String purpose,
  }) {
    return medusaRequest(
      '/admin/vendor/otp/send',
      method: 'POST',
      body: {'purpose': purpose},
    );
  }

  Future<ApiCallResult> saveUkBankAccount({
    required MerchantIdentity identity,
    required String bankName,
    required String bankCode,
    required String sortCode,
    required String accountNumber,
    required String accountName,
    String iban = '',
    required String otpCode,
  }) {
    return medusaRequest(
      '/admin/vendor/bank-account/save',
      method: 'POST',
      userId: identity.medusaUserId,
      email: identity.email,
      storeId: identity.storeId,
      body: {
        'bank_name': bankName,
        'bank_code': bankCode,
        'sort_code': formatSortCode(sortCode),
        'account_number': accountNumber.replaceAll(RegExp(r'\D'), ''),
        'account_name': accountName.trim(),
        'iban': iban.trim().toUpperCase(),
        'currency': 'gbp',
        'otp_code': otpCode.trim(),
      },
    );
  }

  Future<ApiCallResult> requestGbpPayout({
    required MerchantIdentity identity,
    required double amount,
    required String otpCode,
    String note = '',
  }) {
    return medusaRequest(
      '/admin/vendor/payout/request',
      method: 'POST',
      userId: identity.medusaUserId,
      email: identity.email,
      storeId: identity.storeId,
      body: {
        'amount': amount,
        'currency': 'gbp',
        'otp_code': otpCode.trim(),
        'note': note.trim(),
      },
    );
  }

  /* ── Additional Catalogue, Order, CRM, Promo & Shop Helpers ──────────── */
  Future<List<String>> fetchProductGallery(String productId) async {
    final joins = await sb
        .from('product_images')
        .select('image_id')
        .eq('product_id', productId);
    final imgIds = joins
        .map<String?>((r) => r['image_id']?.toString())
        .whereType<String>()
        .toList();
    if (imgIds.isEmpty) return [];
    final rows = await sb
        .from('image')
        .select('url')
        .inFilter('id', imgIds)
        .isFilter('deleted_at', null);
    return rows
        .map<String>((r) => r['url']?.toString() ?? '')
        .where((u) => u.trim().isNotEmpty)
        .toList();
  }

  Future<void> toggleProductStatus(
    String productId,
    String nextStatus,
    String? storeId,
  ) async {
    await sb.from('product').update({
      'status': nextStatus,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', productId);
    if (nextStatus == 'published') {
      await ensureStorefrontBindings(productId, storeId);
    }
  }

  Future<void> archiveProduct(String productId) async {
    final nowIso = DateTime.now().toUtc().toIso8601String();
    await sb.from('product').update({
      'status': 'draft',
      'deleted_at': nowIso,
      'updated_at': nowIso,
    }).eq('id', productId);
  }

  Future<void> syncUnlinkedProducts(List<String> productIds, String storeId) async {
    for (final pid in productIds) {
      await ensureStorefrontBindings(pid, storeId);
    }
  }

  Future<void> addOrderNote(String orderId, String value, String? authorId) async {
    final nowIso = DateTime.now().toUtc().toIso8601String();
    await sb.from('note').insert({
      'id': generateMedusaId('note'),
      'value': value.trim(),
      'resource_type': 'order',
      'resource_id': orderId,
      'author_id': authorId,
      'created_at': nowIso,
      'updated_at': nowIso,
    });
  }

  Future<void> updateOrderStatus(String orderId, String status) async {
    final nowIso = DateTime.now().toUtc().toIso8601String();
    await sb.from('order').update({
      'status': status,
      if (status == 'canceled') 'canceled_at': nowIso,
      'updated_at': nowIso,
    }).eq('id', orderId);
  }

  Future<void> updateOrderAddress(
    String addressId, {
    required String firstName,
    required String lastName,
    required String address1,
    required String address2,
    required String city,
    required String province,
    required String postalCode,
    required String phone,
  }) async {
    await sb.from('address').update({
      'first_name': firstName.trim(),
      'last_name': lastName.trim(),
      'address_1': address1.trim(),
      'address_2': address2.trim(),
      'city': city.trim(),
      'province': province.trim(),
      'postal_code': formatUkPostcode(postalCode),
      'phone': phone.trim(),
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', addressId);
  }

  Future<List<FulfillmentRecord>> fetchShopShipments(String storeId) async {
    final ordRows = await sb
        .from('order')
        .select('id, display_id, email')
        .eq('store_id', storeId)
        .order('created_at', ascending: false)
        .limit(120);
    if (ordRows.isEmpty) return [];
    final ordMap = {for (final o in ordRows) o['id'].toString(): o};
    final oIds = ordMap.keys.toList();

    final fulRows = await sb
        .from('fulfillment')
        .select('*')
        .inFilter('order_id', oIds)
        .order('created_at', ascending: false)
        .limit(100);
    if (fulRows.isEmpty) return [];

    final fulIds = fulRows.map<String>((f) => f['id'].toString()).toList();
    final tlRows = await sb
        .from('tracking_link')
        .select('fulfillment_id, tracking_number, url')
        .inFilter('fulfillment_id', fulIds);
    final tlByFul = <String, Map<String, dynamic>>{};
    for (final t in tlRows) {
      tlByFul.putIfAbsent(t['fulfillment_id'].toString(), () => t);
    }

    return fulRows.map<FulfillmentRecord>((f) {
      final oid = f['order_id'].toString();
      final ord = ordMap[oid];
      final meta = f['metadata'] is Map
          ? Map<String, dynamic>.from(f['metadata'] as Map)
          : <String, dynamic>{};
      final tl = tlByFul[f['id'].toString()];
      return FulfillmentRecord(
        id: f['id'].toString(),
        orderId: oid,
        carrier: extractSafeString(meta['carrier']).isEmpty
            ? 'UK Courier'
            : extractSafeString(meta['carrier']),
        trackingNumber: extractSafeString(meta['tracking_number']).isNotEmpty
            ? extractSafeString(meta['tracking_number'])
            : extractSafeString(tl?['tracking_number']),
        trackingUrl: extractSafeString(meta['tracking_url']).isNotEmpty
            ? extractSafeString(meta['tracking_url'])
            : extractSafeString(tl?['url']),
        dispatchMode: extractSafeString(meta['dispatch_mode']).isEmpty
            ? 'uk_courier'
            : extractSafeString(meta['dispatch_mode']),
        notes: extractSafeString(meta['notes']),
        shippedAt: DateTime.tryParse(f['shipped_at']?.toString() ?? ''),
        createdAt: DateTime.tryParse(f['created_at']?.toString() ?? '') ?? DateTime.now(),
        orderDisplayId: (ord?['display_id'] as num?)?.toInt(),
        orderEmail: ord?['email']?.toString(),
      );
    }).toList();
  }

  Future<List<ShopperSummary>> fetchShopShoppers(String storeId) async {
    final orders = await fetchShopOrders(storeId);
    if (orders.isEmpty) return [];

    final custIds = orders
        .map((o) => o.customerId)
        .whereType<String>()
        .toSet()
        .toList();
    final custMap = <String, Map<String, dynamic>>{};
    if (custIds.isNotEmpty) {
      final rows = await sb
          .from('customer')
          .select('id, email, first_name, last_name, phone')
          .inFilter('id', custIds);
      for (final c in rows) {
        custMap[c['id'].toString()] = c;
      }
    }

    final grouped = <String, List<OrderRecord>>{};
    for (final o in orders) {
      final key = (o.customerId != null && o.customerId!.isNotEmpty)
          ? o.customerId!
          : o.email.toLowerCase();
      grouped.putIfAbsent(key, () => []).add(o);
    }

    final summaries = <ShopperSummary>[];
    grouped.forEach((key, list) {
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      final latest = list.first;
      final c = latest.customerId != null ? custMap[latest.customerId!] : null;
      final fullName =
          '${c?['first_name'] ?? ''} ${c?['last_name'] ?? ''}'.trim();
      final totalSpent = list
          .where((o) => o.status != 'canceled')
          .fold<int>(0, (sum, o) => sum + o.totalPence);
      final locParts = [latest.shippingCity ?? '', latest.shippingPostcode ?? '']
          .where((s) => s.trim().isNotEmpty)
          .toList();
      summaries.add(
        ShopperSummary(
          id: key,
          email: (c?['email']?.toString() ?? latest.email).trim(),
          displayName: fullName.isNotEmpty
              ? fullName
              : (latest.email.contains('@')
                  ? latest.email.split('@').first
                  : 'UK Shopper'),
          phone: c?['phone']?.toString(),
          orderCount: list.length,
          totalSpentPence: totalSpent,
          lastOrderAt: latest.createdAt,
          lastLocation: locParts.isEmpty ? 'United Kingdom' : locParts.join(' · '),
          orders: list,
        ),
      );
    });

    summaries.sort((a, b) => b.totalSpentPence.compareTo(a.totalSpentPence));
    return summaries;
  }

  Future<List<PromotionRecord>> fetchStorePromotions(String storeId) async {
    final rows = await sb
        .from('discount')
        .select('id, code, is_disabled, rule_id, usage_count, usage_limit, ends_at, metadata')
        .isFilter('deleted_at', null)
        .order('created_at', ascending: false)
        .limit(120);

    final scoped = rows
        .where((r) => r['metadata'] is Map && r['metadata']['store_id'] == storeId)
        .toList();
    if (scoped.isEmpty) return [];

    final ruleIds = scoped
        .map<String?>((r) => r['rule_id']?.toString())
        .whereType<String>()
        .toSet()
        .toList();
    final ruleMap = <String, Map<String, dynamic>>{};
    if (ruleIds.isNotEmpty) {
      final rules = await sb
          .from('discount_rule')
          .select('id, type, value, description')
          .inFilter('id', ruleIds);
      for (final r in rules) {
        ruleMap[r['id'].toString()] = r;
      }
    }

    return scoped.map<PromotionRecord>((d) {
      final rid = d['rule_id']?.toString() ?? '';
      final rule = ruleMap[rid];
      return PromotionRecord(
        id: d['id'].toString(),
        ruleId: rid,
        code: d['code']?.toString() ?? '',
        isDisabled: d['is_disabled'] == true,
        ruleType: (rule?['type']?.toString() ?? 'percentage').toLowerCase(),
        value: (rule?['value'] as num?)?.toInt() ?? 0,
        description: rule?['description']?.toString() ?? '',
        usageCount: (d['usage_count'] as num?)?.toInt() ?? 0,
        usageLimit: (d['usage_limit'] as num?)?.toInt(),
        endsAt: DateTime.tryParse(d['ends_at']?.toString() ?? ''),
      );
    }).toList();
  }

  Future<void> saveStorePromotion({
    required String storeId,
    required String code,
    required String ruleType,
    required int value,
    required String description,
    int? usageLimit,
    DateTime? endsAt,
  }) async {
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final ruleId = generateMedusaId('dru');
    final discId = generateMedusaId('disc');
    final cleanCode = code.trim().toUpperCase().replaceAll(RegExp(r'\s+'), '');

    await sb.from('discount_rule').insert({
      'id': ruleId,
      'type': ruleType,
      'value': value,
      'allocation': 'total',
      'description': description.trim().isEmpty
          ? (ruleType == 'percentage'
              ? '$value% off Rayvvin UK basket'
              : '${formatPence(value, 'gbp')} off Rayvvin UK basket')
          : description.trim(),
      'created_at': nowIso,
      'updated_at': nowIso,
    });

    await sb.from('discount').insert({
      'id': discId,
      'code': cleanCode,
      'is_dynamic': false,
      'rule_id': ruleId,
      'is_disabled': false,
      'starts_at': nowIso,
      'ends_at': endsAt?.toUtc().toIso8601String(),
      'usage_limit': usageLimit,
      'usage_count': 0,
      'metadata': {'store_id': storeId, 'currency': 'gbp'},
      'created_at': nowIso,
      'updated_at': nowIso,
    });

    try {
      await sb.from('discount_regions').insert({
        'discount_id': discId,
        'region_id': RayvvinConfig.ukRegionId,
      });
    } catch (_) {}
  }

  Future<void> toggleStorePromotion(String discountId, bool nextDisabled) async {
    await sb.from('discount').update({
      'is_disabled': nextDisabled,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', discountId);
  }

  Future<void> deleteStorePromotion(String discountId) async {
    final nowIso = DateTime.now().toUtc().toIso8601String();
    await sb.from('discount').update({
      'is_disabled': true,
      'deleted_at': nowIso,
      'updated_at': nowIso,
    }).eq('id', discountId);
  }

  Future<void> updateShopProfile(
    String storeId, {
    required String name,
    required Map<String, dynamic> metadata,
  }) async {
    await sb.from('store').update({
      'name': name.trim(),
      'metadata': metadata,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', storeId);
  }
}
