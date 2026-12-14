import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/food_models.dart';
import '../theme/app_theme.dart';
import 'store_profile_screen.dart';

class StoreMapScreen extends StatefulWidget {
  final List<SellerPublicProfile> stores;
  final List<FoodItem> foods;

  const StoreMapScreen({
    super.key,
    required this.stores,
    required this.foods,
  });

  @override
  State<StoreMapScreen> createState() => _StoreMapScreenState();
}

class _StoreMapScreenState extends State<StoreMapScreen> {
  final MapController _mapController = MapController();
  SellerPublicProfile? _selectedStore;

  List<SellerPublicProfile> get _storesWithCoords =>
      widget.stores.where((s) => s.hasCoordinates).toList();

  @override
  void initState() {
    super.initState();
    if (_storesWithCoords.isNotEmpty) {
      _selectedStore = _storesWithCoords.first;
    }
  }

  @override
  void didUpdateWidget(covariant StoreMapScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final mapped = _storesWithCoords;
    if (mapped.isNotEmpty &&
        (_selectedStore == null ||
            !mapped.any((s) => s.id == _selectedStore!.id))) {
      final first = mapped.first;
      setState(() => _selectedStore = first);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        try {
          _mapController.move(LatLng(first.latitude!, first.longitude!), 13);
        } catch (_) {}
      });
    }
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _openGoogleMaps(SellerPublicProfile store) async {
    if (!store.hasCoordinates) return;
    final uri = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=${store.latitude},${store.longitude}',
    );
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final mappedStores = _storesWithCoords;
    final initialCenter = mappedStores.isNotEmpty
        ? LatLng(mappedStores.first.latitude!, mappedStores.first.longitude!)
        : const LatLng(0.5071, 101.4478);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Peta Toko Sumber Bahan'),
      ),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: initialCenter,
              initialZoom: 13,
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'id.foodrescue.foodrescue_mobile',
              ),
              MarkerLayer(
                markers: mappedStores.map((store) {
                  final isSelected = _selectedStore?.id == store.id;
                  return Marker(
                    point: LatLng(store.latitude!, store.longitude!),
                    width: isSelected ? 52 : 42,
                    height: isSelected ? 52 : 42,
                    alignment: Alignment.topCenter,
                    child: GestureDetector(
                      onTap: () => setState(() => _selectedStore = store),
                      child: Icon(
                        Icons.location_pin,
                        size: isSelected ? 50 : 40,
                        color: isSelected
                            ? AppColors.accentAmber
                            : AppColors.primary,
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),

          // Info Badge Jumlah Toko di Peta
          Positioned(
            top: 12,
            left: 14,
            right: 14,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.95),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.storefront_rounded,
                    size: 18,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${mappedStores.length} toko sumber bahan aktif di peta. Ketuk pin untuk lihat detail.',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Kartu Preview Toko Terpilih (ala Shopee Map)
          if (_selectedStore != null)
            Positioned(
              left: 14,
              right: 14,
              bottom: 16,
              child: Card(
                elevation: 4,
                shadowColor: Colors.black.withValues(alpha: 0.12),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: AppColors.primarySoft,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              _selectedStore!.storeName
                                  .substring(
                                    0,
                                    _selectedStore!.storeName.length >= 2 ? 2 : 1,
                                  )
                                  .toUpperCase(),
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                color: AppColors.primaryDark,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _selectedStore!.storeName,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  _selectedStore!.address ??
                                      'Alamat penjemputan terdaftar',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => _openGoogleMaps(_selectedStore!),
                              icon: const Icon(Icons.map_outlined, size: 16),
                              label: const Text('Google Maps'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: FilledButton(
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => StoreProfileScreen(
                                      sellerId: _selectedStore!.id,
                                      initialProfile: _selectedStore,
                                    ),
                                  ),
                                );
                              },
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                minimumSize: const Size(0, 44),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              child: const Text(
                                'Kunjungi Toko',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
