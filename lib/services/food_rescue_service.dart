import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/food_models.dart';

class CatalogData {
  final List<FoodItem> foods;
  final List<FoodCategory> categories;
  final List<SellerPublicProfile> stores;

  const CatalogData({
    required this.foods,
    required this.categories,
    required this.stores,
  });
}

class AdminOverviewData {
  final int totalStores;
  final int totalFoods;
  final int availableFoods;
  final int totalOrders;
  final int pendingOrders;
  final int completedOrders;
  final int totalStockKg;

  const AdminOverviewData({
    required this.totalStores,
    required this.totalFoods,
    required this.availableFoods,
    required this.totalOrders,
    required this.pendingOrders,
    required this.completedOrders,
    required this.totalStockKg,
  });
}

class FoodRescueService {
  static SupabaseClient get _client => Supabase.instance.client;

  static User? get currentUser => _client.auth.currentUser;

  /// Mengambil katalog bahan pakan aktual, kategori, dan profil publik toko dari Supabase.
  static Future<CatalogData> fetchCatalog() async {
    final results = await Future.wait<dynamic>([
      _client
          .from('foods')
          .select('*, categories(name)')
          .order('created_at', ascending: false),
      _client.from('categories').select('id, name').order('id'),
      _client.from('seller_public_profiles').select(
            'id, store_name, address, latitude, longitude, phone, is_phone_public, is_location_complete',
          ),
    ]);

    final rawFoods = (results[0] as List).cast<Map<String, dynamic>>();
    final rawCategories = (results[1] as List).cast<Map<String, dynamic>>();
    final rawStores = (results[2] as List).cast<Map<String, dynamic>>();

    final stores = rawStores.map(SellerPublicProfile.fromJson).toList();
    final storeMap = {for (final s in stores) s.id: s};

    final foods = rawFoods
        .map(
          (f) => FoodItem.fromJson(
            f,
            sellerProfile: storeMap[(f['seller_id'] ?? '').toString()],
          ),
        )
        .toList();

    final categories = rawCategories.map(FoodCategory.fromJson).toList();

    return CatalogData(foods: foods, categories: categories, stores: stores);
  }

  /// Mengambil detail 1 toko & seluruh bahan pakannya.
  static Future<({SellerPublicProfile? store, List<FoodItem> foods})>
      fetchStoreDetail(String sellerId) async {
    final storeRow = await _client
        .from('seller_public_profiles')
        .select(
          'id, store_name, address, latitude, longitude, phone, is_phone_public, is_location_complete',
        )
        .eq('id', sellerId)
        .maybeSingle();

    SellerPublicProfile? store;
    if (storeRow != null) {
      store = SellerPublicProfile.fromJson(storeRow);
    }

    final rawFoods = await _client
        .from('foods')
        .select('*, categories(name)')
        .eq('seller_id', sellerId)
        .order('created_at', ascending: false);

    final foods = (rawFoods as List)
        .cast<Map<String, dynamic>>()
        .map((f) => FoodItem.fromJson(f, sellerProfile: store))
        .toList();

    return (store: store, foods: foods);
  }

  /// Login Supabase Auth.
  static Future<void> signIn({
    required String email,
    required String password,
  }) async {
    await _client.auth.signInWithPassword(
      email: email.trim().toLowerCase(),
      password: password,
    );
  }

  /// Registrasi akun baru (hanya role publik: buyer / seller).
  static Future<AuthResponse> signUp({
    required String name,
    required String email,
    required String password,
    required String role,
  }) async {
    final safeRole = role == 'seller' ? 'seller' : 'buyer';
    return _client.auth.signUp(
      email: email.trim().toLowerCase(),
      password: password,
      data: {'name': name.trim(), 'role': safeRole},
    );
  }

  static Future<void> signOut() async {
    await _client.auth.signOut();
  }

  /// Mengambil profil pengguna aktif beserta role terverifikasi dari database.
  static Future<UserProfile?> fetchCurrentUserProfile() async {
    final user = _client.auth.currentUser;
    if (user == null) return null;

    String role = 'buyer';
    try {
      final rpcRole = await _client.rpc('get_my_role');
      if (rpcRole is String &&
          ['buyer', 'seller', 'courier', 'admin'].contains(rpcRole)) {
        role = rpcRole;
      }
    } catch (_) {
      // Fallback baca dari public.users di bawah
    }

    Map<String, dynamic>? row;
    try {
      row = await _client
          .from('users')
          .select(
            'name, role, store_name, phone, is_phone_public, address, latitude, longitude',
          )
          .eq('id', user.id)
          .maybeSingle();
    } catch (_) {
      // Fallback minimal jika sebagian kolom belum dimigrasi
      row = await _client
          .from('users')
          .select('role, address, latitude, longitude')
          .eq('id', user.id)
          .maybeSingle();
    }

    final dbRole = row?['role']?.toString();
    if (dbRole != null &&
        ['buyer', 'seller', 'courier', 'admin'].contains(dbRole)) {
      role = dbRole;
    }

    final metaName = user.userMetadata?['name']?.toString();
    final displayName = (row?['name']?.toString().trim().isNotEmpty == true)
        ? row!['name'].toString().trim()
        : (metaName?.trim().isNotEmpty == true
            ? metaName!.trim()
            : (user.email?.split('@').first ?? 'Pengguna'));

    return UserProfile(
      id: user.id,
      email: user.email ?? '',
      name: displayName,
      role: role,
      storeName: row?['store_name']?.toString(),
      phone: row?['phone']?.toString(),
      isPhonePublic: row?['is_phone_public'] == true,
      address: row?['address']?.toString(),
      latitude: row?['latitude'] != null
          ? double.tryParse(row!['latitude'].toString())
          : null,
      longitude: row?['longitude'] != null
          ? double.tryParse(row!['longitude'].toString())
          : null,
    );
  }

  /// Memperbarui profil toko & titik lokasi penjemputan di tabel public.users.
  static Future<void> updateStoreProfile({
    required String storeName,
    String? phone,
    required bool isPhonePublic,
    required String address,
    required double latitude,
    required double longitude,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw Exception('Sesi login telah berakhir. Silakan masuk kembali.');
    }

    await _client.from('users').update({
      'store_name': storeName.trim(),
      'phone': phone?.trim().isNotEmpty == true ? phone!.trim() : null,
      'is_phone_public': isPhonePublic,
      'address': address.trim(),
      'latitude': latitude,
      'longitude': longitude,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', user.id);
  }

  /// Membuat pesanan atomik melalui RPC `create_order_atomic`.
  static Future<({int orderId, double totalAmount, String status})>
      createOrderAtomic({
    required int foodId,
    required int quantity,
    required String pickupMethod,
    String? shippingAddress,
  }) async {
    final res = await _client.rpc('create_order_atomic', params: {
      'p_food_id': foodId,
      'p_quantity': quantity,
      'p_pickup_method': pickupMethod,
      'p_shipping_address':
          pickupMethod == 'delivery' ? shippingAddress?.trim() : null,
    });

    final map = Map<String, dynamic>.from(res as Map);
    return (
      orderId: (map['order_id'] as num).toInt(),
      totalAmount: double.tryParse((map['total_amount'] ?? '0').toString()) ?? 0,
      status: (map['status'] ?? 'pending').toString(),
    );
  }

  /// Mengambil daftar pesanan (otomatis difilter oleh RLS sesuai role pengguna).
  /// Mencoba membaca kolom pembayaran W7 dengan fallback aman ke skema W1-W6.
  static Future<List<OrderModel>> fetchOrders() async {
    if (_client.auth.currentUser == null) return [];

    const w7Select = '''
      id,
      buyer_id,
      total_amount,
      status,
      pickup_method,
      shipping_address,
      payment_status,
      payment_method,
      payment_reference,
      created_at,
      order_items (
        id,
        food_id,
        seller_id,
        quantity,
        price,
        subtotal,
        foods (
          id,
          name,
          image_url,
          unit
        )
      )
    ''';

    const baseSelect = '''
      id,
      buyer_id,
      total_amount,
      status,
      pickup_method,
      shipping_address,
      created_at,
      order_items (
        id,
        food_id,
        seller_id,
        quantity,
        price,
        subtotal,
        foods (
          id,
          name,
          image_url,
          unit
        )
      )
    ''';

    List<Map<String, dynamic>> rawOrders;
    try {
      final res = await _client
          .from('orders')
          .select(w7Select)
          .order('created_at', ascending: false);
      rawOrders = (res as List).cast<Map<String, dynamic>>();
    } catch (_) {
      final res = await _client
          .from('orders')
          .select(baseSelect)
          .order('created_at', ascending: false);
      rawOrders = (res as List).cast<Map<String, dynamic>>();
    }

    final rawStoresRes = await _client.from('seller_public_profiles').select(
          'id, store_name, address, latitude, longitude, phone, is_phone_public, is_location_complete',
        );
    final rawStores = (rawStoresRes as List).cast<Map<String, dynamic>>();
    final storeMap = {
      for (final s in rawStores.map(SellerPublicProfile.fromJson)) s.id: s,
    };

    return rawOrders
        .map((o) => OrderModel.fromJson(o, sellerMap: storeMap))
        .toList();
  }

  static Future<void> cancelOrderAtomic({
    required int orderId,
    String reason = 'Dibatalkan melalui aplikasi mobile',
    bool restock = true,
  }) async {
    await _client.rpc('cancel_order_atomic', params: {
      'p_order_id': orderId,
      'p_reason': reason,
      'p_restock': restock,
    });
  }

  static Future<void> updateOrderStatus({
    required int orderId,
    required String targetStatus,
  }) async {
    await _client.rpc('update_order_status', params: {
      'p_order_id': orderId,
      'p_target_status': targetStatus,
    });
  }

  /// Menyimpan status pembayaran (graceful fallback bila migrasi W7 belum diterapkan di Supabase).
  static Future<bool> recordOrderPayment({
    required int orderId,
    required String paymentStatus,
    required String paymentMethod,
    required String paymentReference,
  }) async {
    try {
      await _client.rpc('update_order_payment_status', params: {
        'p_order_id': orderId,
        'p_payment_status': paymentStatus,
        'p_payment_method': paymentMethod,
        'p_payment_reference': paymentReference,
      });
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Menambah bahan pakan baru oleh Seller/Admin.
  static Future<void> createFoodListing({
    required String name,
    required String description,
    required int categoryId,
    required String type,
    required double price,
    required int quantity,
    required String unit,
    required String condition,
    required String targetLivestock,
    required String pickupMethod,
    required DateTime availableUntil,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw Exception('Silakan login terlebih dahulu.');
    }

    await _client.from('foods').insert({
      'seller_id': user.id,
      'category_id': categoryId,
      'name': name.trim(),
      'description': description.trim(),
      'type': type,
      'price': type == 'donation' ? 0 : price,
      'quantity': quantity,
      'unit': unit,
      'condition': condition,
      'target_livestock': targetLivestock.trim().isEmpty
          ? 'Semua Ternak'
          : targetLivestock.trim(),
      'pickup_method': pickupMethod,
      'status': 'available',
      'available_from': DateTime.now().toUtc().toIso8601String(),
      'available_until': availableUntil.toUtc().toIso8601String(),
    });
  }

  /// Mengambil statistik ringkasan untuk Admin.
  static Future<AdminOverviewData> fetchAdminOverview() async {
    final catalog = await fetchCatalog();
    final orders = await fetchOrders();

    return AdminOverviewData(
      totalStores: catalog.stores.length,
      totalFoods: catalog.foods.length,
      availableFoods: catalog.foods.where((f) => f.isAvailable).length,
      totalOrders: orders.length,
      pendingOrders: orders.where((o) => o.status == 'pending').length,
      completedOrders: orders.where((o) => o.status == 'completed').length,
      totalStockKg: catalog.foods.fold<int>(0, (acc, f) => acc + f.quantity),
    );
  }
}
