import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/food_models.dart';
import '../services/food_rescue_service.dart';
import '../theme/app_theme.dart';
import '../widgets/food_card.dart';
import 'food_detail_screen.dart';

class StoreProfileScreen extends StatefulWidget {
  final String sellerId;
  final SellerPublicProfile? initialProfile;

  const StoreProfileScreen({
    super.key,
    required this.sellerId,
    this.initialProfile,
  });

  @override
  State<StoreProfileScreen> createState() => _StoreProfileScreenState();
}

class _StoreProfileScreenState extends State<StoreProfileScreen> {
  SellerPublicProfile? _store;
  List<FoodItem> _foods = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _store = widget.initialProfile;
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await FoodRescueService.fetchStoreDetail(widget.sellerId);
      if (mounted) {
        setState(() {
          _store = res.store ?? _store;
          _foods = res.foods;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openGoogleMaps() async {
    if (_store == null || !_store!.hasCoordinates) return;
    final uri = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=${_store!.latitude},${_store!.longitude}',
    );
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final store = _store;
    final totalStock = _foods.fold<int>(0, (sum, f) => sum + f.quantity);
    final activeCount = _foods.where((f) => f.isAvailable).length;

    return Scaffold(
      appBar: AppBar(
        title: Text(store?.storeName ?? 'Profil Toko'),
      ),
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Banner Toko ala Shopee
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppColors.primaryDeep,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          (store?.storeName ?? 'FR')
                              .substring(
                                0,
                                (store?.storeName.length ?? 2) >= 2 ? 2 : 1,
                              )
                              .toUpperCase(),
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'MITRA SUMBER BAHAN TERDAFTAR',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primaryBorder,
                                letterSpacing: 0.6,
                              ),
                            ),
                            Text(
                              store?.storeName ?? 'Toko Sumber Bahan',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        size: 16,
                        color: AppColors.primaryBorder,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          store?.address?.isNotEmpty == true
                              ? store!.address!
                              : 'Alamat penjemputan belum dilengkapi',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (store?.phone != null && store!.phone!.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(
                          Icons.phone_outlined,
                          size: 15,
                          color: AppColors.primaryBorder,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          store.phone!,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      _StatPill(label: 'Listing', value: '${_foods.length}'),
                      const SizedBox(width: 8),
                      _StatPill(label: 'Aktif', value: '$activeCount'),
                      const SizedBox(width: 8),
                      _StatPill(label: 'Total Stok', value: '$totalStock unit'),
                    ],
                  ),
                ],
              ),
            ),

            // Peta Lokasi Toko + Google Maps
            if (store != null && store.hasCoordinates) ...[
              const SizedBox(height: 14),
              Card(
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    SizedBox(
                      height: 180,
                      child: FlutterMap(
                        options: MapOptions(
                          initialCenter:
                              LatLng(store.latitude!, store.longitude!),
                          initialZoom: 15,
                          interactionOptions: const InteractionOptions(
                            flags: InteractiveFlag.none,
                          ),
                        ),
                        children: [
                          TileLayer(
                            urlTemplate:
                                'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                            userAgentPackageName:
                                'id.foodrescue.foodrescue_mobile',
                          ),
                          MarkerLayer(
                            markers: [
                              Marker(
                                point:
                                    LatLng(store.latitude!, store.longitude!),
                                width: 42,
                                height: 42,
                                alignment: Alignment.topCenter,
                                child: const Icon(
                                  Icons.location_pin,
                                  size: 42,
                                  color: AppColors.primary,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'GPS: ${store.latitude!.toStringAsFixed(4)}, ${store.longitude!.toStringAsFixed(4)}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: AppColors.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          FilledButton.icon(
                            onPressed: _openGoogleMaps,
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            icon: const Icon(Icons.directions_rounded, size: 16),
                            label: const Text(
                              'Google Maps',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 18),
            Text(
              'Bahan Pakan dari Toko Ini (${_foods.length})',
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),

            if (_loading)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(
                  child: CircularProgressIndicator(color: AppColors.primary),
                ),
              )
            else if (_foods.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'Toko ini belum memiliki listing bahan pakan.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                ),
              )
            else
              ..._foods.map(
                (f) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: FoodCard(
                    food: f,
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => FoodDetailScreen(food: f),
                        ),
                      );
                    },
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  final String label;
  final String value;

  const _StatPill({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w900,
                color: Colors.white,
              ),
            ),
            Text(
              label,
              style: const TextStyle(
                fontSize: 10.5,
                color: AppColors.primaryBorder,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
