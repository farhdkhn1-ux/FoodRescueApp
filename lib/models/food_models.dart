class FoodCategory {
  final int id;
  final String name;

  const FoodCategory({required this.id, required this.name});

  factory FoodCategory.fromJson(Map<String, dynamic> json) {
    return FoodCategory(
      id: (json['id'] as num).toInt(),
      name: (json['name'] ?? 'Bahan Pakan').toString(),
    );
  }
}

class SellerPublicProfile {
  final String id;
  final String storeName;
  final String? address;
  final double? latitude;
  final double? longitude;
  final String? phone;
  final bool isPhonePublic;
  final bool isLocationComplete;

  const SellerPublicProfile({
    required this.id,
    required this.storeName,
    this.address,
    this.latitude,
    this.longitude,
    this.phone,
    this.isPhonePublic = false,
    this.isLocationComplete = false,
  });

  bool get hasCoordinates => latitude != null && longitude != null;

  factory SellerPublicProfile.fromJson(Map<String, dynamic> json) {
    final rawId = (json['id'] ?? '').toString();
    final shortId = rawId.length >= 8 ? rawId.substring(0, 8) : rawId;
    return SellerPublicProfile(
      id: rawId,
      storeName: (json['store_name'] as String?)?.trim().isNotEmpty == true
          ? (json['store_name'] as String).trim()
          : 'Sumber Bahan #$shortId',
      address: (json['address'] as String?)?.trim(),
      latitude: json['latitude'] != null
          ? double.tryParse(json['latitude'].toString())
          : null,
      longitude: json['longitude'] != null
          ? double.tryParse(json['longitude'].toString())
          : null,
      phone: (json['phone'] as String?)?.trim(),
      isPhonePublic: json['is_phone_public'] == true,
      isLocationComplete: json['is_location_complete'] == true,
    );
  }
}

class FoodItem {
  final int id;
  final String sellerId;
  final int categoryId;
  final String categoryName;
  final String name;
  final String description;
  final String? imageUrl;
  final int quantity;
  final String unit;
  final double price;
  final String type; // 'sale' | 'donation'
  final String condition;
  final String? targetLivestock;
  final String? storageInstructions;
  final String? availableFrom;
  final String? availableUntil;
  final String pickupMethod; // 'pickup' | 'delivery' | 'both'
  final String status; // 'available' | 'sold_out'
  final String? createdAt;
  final SellerPublicProfile? sellerProfile;

  const FoodItem({
    required this.id,
    required this.sellerId,
    required this.categoryId,
    required this.categoryName,
    required this.name,
    required this.description,
    this.imageUrl,
    required this.quantity,
    required this.unit,
    required this.price,
    required this.type,
    required this.condition,
    this.targetLivestock,
    this.storageInstructions,
    this.availableFrom,
    this.availableUntil,
    required this.pickupMethod,
    required this.status,
    this.createdAt,
    this.sellerProfile,
  });

  bool get isDonation => type == 'donation' || price <= 0;

  bool get isNotYetAvailable {
    if (availableFrom == null || availableFrom!.isEmpty) return false;
    final dt = DateTime.tryParse(availableFrom!);
    if (dt == null) return false;
    return dt.isAfter(DateTime.now());
  }

  bool get isExpired {
    if (availableUntil == null || availableUntil!.isEmpty) return false;
    final dt = DateTime.tryParse(availableUntil!);
    if (dt == null) return false;
    return dt.isBefore(DateTime.now());
  }

  bool get isAvailable =>
      !isNotYetAvailable && !isExpired && status == 'available' && quantity > 0;

  FoodItem copyWith({SellerPublicProfile? sellerProfile}) {
    return FoodItem(
      id: id,
      sellerId: sellerId,
      categoryId: categoryId,
      categoryName: categoryName,
      name: name,
      description: description,
      imageUrl: imageUrl,
      quantity: quantity,
      unit: unit,
      price: price,
      type: type,
      condition: condition,
      targetLivestock: targetLivestock,
      storageInstructions: storageInstructions,
      availableFrom: availableFrom,
      availableUntil: availableUntil,
      pickupMethod: pickupMethod,
      status: status,
      createdAt: createdAt,
      sellerProfile: sellerProfile ?? this.sellerProfile,
    );
  }

  factory FoodItem.fromJson(
    Map<String, dynamic> json, {
    SellerPublicProfile? sellerProfile,
  }) {
    String catName = 'Bahan Pakan';
    final rawCat = json['categories'];
    if (rawCat is Map && rawCat['name'] != null) {
      catName = rawCat['name'].toString();
    } else if (rawCat is List && rawCat.isNotEmpty && rawCat.first is Map) {
      catName = (rawCat.first['name'] ?? catName).toString();
    }

    return FoodItem(
      id: (json['id'] as num).toInt(),
      sellerId: (json['seller_id'] ?? '').toString(),
      categoryId: (json['category_id'] as num?)?.toInt() ?? 0,
      categoryName: catName,
      name: (json['name'] ?? 'Bahan Pakan').toString(),
      description: (json['description'] ?? '').toString(),
      imageUrl: (json['image_url'] as String?)?.trim().isNotEmpty == true
          ? (json['image_url'] as String).trim()
          : null,
      quantity: (json['quantity'] as num?)?.toInt() ?? 0,
      unit: (json['unit'] ?? 'kg').toString(),
      price: double.tryParse((json['price'] ?? '0').toString()) ?? 0,
      type: (json['type'] ?? 'sale').toString(),
      condition: (json['condition'] ?? 'layak').toString(),
      targetLivestock: json['target_livestock']?.toString(),
      storageInstructions: json['storage_instructions']?.toString(),
      availableFrom: json['available_from']?.toString(),
      availableUntil: json['available_until']?.toString(),
      pickupMethod: (json['pickup_method'] ?? 'pickup').toString(),
      status: (json['status'] ?? 'available').toString(),
      createdAt: json['created_at']?.toString(),
      sellerProfile: sellerProfile,
    );
  }
}

class OrderItemModel {
  final int id;
  final int foodId;
  final String sellerId;
  final int quantity;
  final double price;
  final double subtotal;
  final String foodName;
  final String? foodImageUrl;
  final String unit;

  const OrderItemModel({
    required this.id,
    required this.foodId,
    required this.sellerId,
    required this.quantity,
    required this.price,
    required this.subtotal,
    required this.foodName,
    this.foodImageUrl,
    required this.unit,
  });

  factory OrderItemModel.fromJson(Map<String, dynamic> json) {
    final foodMap = json['foods'] is Map
        ? Map<String, dynamic>.from(json['foods'] as Map)
        : <String, dynamic>{};

    return OrderItemModel(
      id: (json['id'] as num).toInt(),
      foodId: (json['food_id'] as num?)?.toInt() ?? 0,
      sellerId: (json['seller_id'] ?? '').toString(),
      quantity: (json['quantity'] as num?)?.toInt() ?? 0,
      price: double.tryParse((json['price'] ?? '0').toString()) ?? 0,
      subtotal: double.tryParse((json['subtotal'] ?? '0').toString()) ?? 0,
      foodName: (foodMap['name'] ?? 'Bahan Pakan #${json['food_id']}').toString(),
      foodImageUrl: foodMap['image_url']?.toString(),
      unit: (foodMap['unit'] ?? 'kg').toString(),
    );
  }
}

class OrderModel {
  final int id;
  final String buyerId;
  final double totalAmount;
  final String status; // pending | confirmed | completed | cancelled
  final String pickupMethod;
  final String? shippingAddress;
  final String? paymentStatus;
  final String? paymentMethod;
  final String? paymentReference;
  final String createdAt;
  final List<OrderItemModel> items;
  final SellerPublicProfile? sellerProfile;

  const OrderModel({
    required this.id,
    required this.buyerId,
    required this.totalAmount,
    required this.status,
    required this.pickupMethod,
    this.shippingAddress,
    this.paymentStatus,
    this.paymentMethod,
    this.paymentReference,
    required this.createdAt,
    required this.items,
    this.sellerProfile,
  });

  bool get isDonation => totalAmount <= 0;

  factory OrderModel.fromJson(
    Map<String, dynamic> json, {
    Map<String, SellerPublicProfile>? sellerMap,
  }) {
    final rawItems = (json['order_items'] as List? ?? [])
        .whereType<Map>()
        .map((e) => OrderItemModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();

    final firstSellerId = rawItems.isNotEmpty ? rawItems.first.sellerId : null;
    final seller = (firstSellerId != null && sellerMap != null)
        ? sellerMap[firstSellerId]
        : null;

    return OrderModel(
      id: (json['id'] as num).toInt(),
      buyerId: (json['buyer_id'] ?? '').toString(),
      totalAmount: double.tryParse((json['total_amount'] ?? '0').toString()) ?? 0,
      status: (json['status'] ?? 'pending').toString(),
      pickupMethod: (json['pickup_method'] ?? 'pickup').toString(),
      shippingAddress: json['shipping_address']?.toString(),
      paymentStatus: json['payment_status']?.toString(),
      paymentMethod: json['payment_method']?.toString(),
      paymentReference: json['payment_reference']?.toString(),
      createdAt: (json['created_at'] ?? '').toString(),
      items: rawItems,
      sellerProfile: seller,
    );
  }
}

class UserProfile {
  final String id;
  final String email;
  final String name;
  final String role; // buyer | seller | courier | admin
  final String? storeName;
  final String? phone;
  final bool isPhonePublic;
  final String? address;
  final double? latitude;
  final double? longitude;

  const UserProfile({
    required this.id,
    required this.email,
    required this.name,
    required this.role,
    this.storeName,
    this.phone,
    this.isPhonePublic = false,
    this.address,
    this.latitude,
    this.longitude,
  });

  bool get isStoreComplete =>
      (storeName?.trim().isNotEmpty ?? false) &&
      (address?.trim().isNotEmpty ?? false) &&
      latitude != null &&
      longitude != null;
}
