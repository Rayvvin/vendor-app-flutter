import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/merchant_models.dart';
import '../services/rayvvin_api.dart';

class MerchantSession extends ChangeNotifier {
  MerchantSession() {
    _init();
  }

  static const String _prefThemeKey = 'rayvvin_flutter_theme';

  bool loading = true;
  MerchantIdentity? identity;
  ThemeMode themeMode = ThemeMode.light;
  String tradingStatus = 'open';

  int ordersToPack = 0;
  int lowStockCount = 0;
  int activePromoCount = 0;

  StreamSubscription<AuthState>? _authSub;

  bool get scopeBlocked =>
      identity != null &&
      (identity!.role == 'admin' ||
          identity!.metadata['is_super_admin'] == true ||
          identity!.metadata['account_scope'] == 'superadmin');

  bool get isAuthenticated => identity != null && !scopeBlocked;

  Future<void> _init() async {
    final prefs = await SharedPreferences.getInstance();
    final savedTheme = prefs.getString(_prefThemeKey);
    if (savedTheme == 'dark') themeMode = ThemeMode.dark;

    await refreshIdentity();

    _authSub = RayvvinApi.instance.sb.auth.onAuthStateChange.listen((data) {
      if (data.session?.user == null) {
        identity = null;
        ordersToPack = 0;
        lowStockCount = 0;
        activePromoCount = 0;
        loading = false;
        notifyListeners();
      } else {
        refreshIdentity();
      }
    });
  }

  Future<void> refreshIdentity() async {
    try {
      final session = RayvvinApi.instance.sb.auth.currentSession;
      if (session?.user == null) {
        identity = null;
        loading = false;
        notifyListeners();
        return;
      }
      identity = await RayvvinApi.instance.resolveIdentity(session!.user);
      tradingStatus = identity?.shop?.tradingStatus ?? 'open';
      await refreshBadges();
    } catch (_) {
      // Keep graceful state
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> refreshBadges() async {
    final storeId = identity?.storeId;
    if (storeId == null || storeId.isEmpty) {
      ordersToPack = 0;
      lowStockCount = 0;
      activePromoCount = 0;
      notifyListeners();
      return;
    }
    try {
      final sb = RayvvinApi.instance.sb;
      final unfulfilled = await sb
          .from('order')
          .select('id')
          .eq('store_id', storeId)
          .eq('fulfillment_status', 'not_fulfilled')
          .neq('status', 'canceled');
      ordersToPack = unfulfilled.length;

      final prods = await sb
          .from('product')
          .select('id')
          .eq('store_id', storeId)
          .isFilter('deleted_at', null)
          .limit(200);
      if (prods.isNotEmpty) {
        final low = await sb
            .from('product_variant')
            .select('id')
            .inFilter('product_id', prods.map((p) => p['id']).toList())
            .isFilter('deleted_at', null)
            .lte('inventory_quantity', 5);
        lowStockCount = low.length;
      } else {
        lowStockCount = 0;
      }

      final promos = await sb
          .from('discount')
          .select('id, metadata')
          .isFilter('deleted_at', null)
          .eq('is_disabled', false)
          .limit(100);
      activePromoCount = promos
          .where((d) => (d['metadata'] is Map) && d['metadata']['store_id'] == storeId)
          .length;

      notifyListeners();
    } catch (_) {}
  }

  Future<void> setTradingStatus(String next) async {
    tradingStatus = next;
    notifyListeners();
    final shop = identity?.shop;
    if (shop == null) return;
    final nextMeta = Map<String, dynamic>.from(shop.metadata)
      ..['trading_status'] = next;
    await RayvvinApi.instance.sb.from('store').update({
      'metadata': nextMeta,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', shop.id);
    await refreshIdentity();
  }

  Future<void> toggleTheme() async {
    themeMode = themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _prefThemeKey,
      themeMode == ThemeMode.dark ? 'dark' : 'light',
    );
  }

  Future<void> signOut() async {
    await RayvvinApi.instance.clearMedusaJwt();
    await RayvvinApi.instance.sb.auth.signOut();
    identity = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }
}
