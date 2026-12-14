import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../models/food_models.dart';
import '../services/food_rescue_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/food_card.dart';
import 'food_detail_screen.dart';
import 'store_profile_screen.dart';

class CatalogScreen extends StatefulWidget {
  final CatalogData? initialData;
  final Future<void> Function()? onRefreshRequested;
  final String? userRole;
  final VoidCallback? onOrderCreated;

  const CatalogScreen({
    super.key,
    this.initialData,
    this.onRefreshRequested,
    this.userRole,
    this.onOrderCreated,
  });

  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  final TextEditingController _searchCtrl = TextEditingController();

  CatalogData? _data;
  bool _loading = true;
  String? _error;

  String _searchQuery = '';
  int? _selectedCategoryId;
  String _selectedCondition = 'all';
  String _sortBy = 'newest'; // newest | nearest | price_asc
  bool _onlyAvailable = false;

  double? _userLat;
  double? _userLng;
  bool _locating = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialData != null) {
      _data = widget.initialData;
      _loading = false;
    } else {
      _loadCatalog();
    }
  }

  @override
  void didUpdateWidget(covariant CatalogScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialData != null && widget.initialData != oldWidget.initialData) {
      _data = widget.initialData;
      _loading = false;
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadCatalog() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (widget.onRefreshRequested != null) {
        await widget.onRefreshRequested!();
        if (mounted) {
          setState(() {
            _data = widget.initialData ?? _data;
            _loading = false;
          });
        }
        return;
      }
      final fresh = await FoodRescueService.fetchCatalog();
      if (mounted) {
        setState(() {
          _data = fresh;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Gagal memuat katalog: $e';
          _loading = false;
        });
      }
    }
  }

  Future<void> _activateLocation() async {
    setState(() => _locating = true);
    try {
      LocationPermission perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Izin GPS diperlukan untuk menampilkan jarak ke toko.'),
            ),
          );
        }
        return;
      }
      final pos = await Geolocator.getCurrentPosition();
      if (mounted) {
        setState(() {
          _userLat = pos.latitude;
          _userLng = pos.longitude;
          _sortBy = 'nearest';
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Lokasi aktif! Menampilkan toko bahan pakan terdekat.'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal membaca GPS: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  List<FoodItem> get _filteredFoods {
    final foods = _data?.foods ?? const <FoodItem>[];
    final q = _searchQuery.trim().toLowerCase();

    final list = foods.where((f) {
      if (q.isNotEmpty) {
        final inName = f.name.toLowerCase().contains(q);
        final inDesc = f.description.toLowerCase().contains(q);
        final inStore = (f.sellerProfile?.storeName ?? '').toLowerCase().contains(q);
        final inAddr = (f.sellerProfile?.address ?? '').toLowerCase().contains(q);
        if (!inName && !inDesc && !inStore && !inAddr) return false;
      }
      if (_selectedCategoryId != null && f.categoryId != _selectedCategoryId) {
        return false;
      }
      if (_selectedCondition != 'all' && f.condition != _selectedCondition) {
        return false;
      }
      if (_onlyAvailable && !f.isAvailable) {
        return false;
      }
      return true;
    }).toList();

    list.sort((a, b) {
      if (_sortBy == 'nearest' && _userLat != null && _userLng != null) {
        final dA = AppFormatters.distanceKm(
              _userLat,
              _userLng,
              a.sellerProfile?.latitude,
              a.sellerProfile?.longitude,
            ) ??
            double.infinity;
        final dB = AppFormatters.distanceKm(
              _userLat,
              _userLng,
              b.sellerProfile?.latitude,
              b.sellerProfile?.longitude,
            ) ??
            double.infinity;
        return dA.compareTo(dB);
      }
      if (_sortBy == 'price_asc') {
        return a.price.compareTo(b.price);
      }
      final dtA = DateTime.tryParse(a.createdAt ?? '') ?? DateTime.fromMillisecondsSinceEpoch(0);
      final dtB = DateTime.tryParse(b.createdAt ?? '') ?? DateTime.fromMillisecondsSinceEpoch(0);
      return dtB.compareTo(dtA);
    });

    return list;
  }

  @override
  Widget build(BuildContext context) {
    final categories = _data?.categories ?? const <FoodCategory>[];
    final foods = _filteredFoods;

    return Scaffold(
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: _loadCatalog,
        child: CustomScrollView(
          slivers: [
            // Header Emerald Bersih & Modern
            SliverToBoxAdapter(
              child: Container(
                decoration: const BoxDecoration(
                  color: AppColors.primaryDeep,
                  borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
                ),
                padding: EdgeInsets.fromLTRB(
                  18,
                  MediaQuery.of(context).padding.top + 14,
                  18,
                  20,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: AppColors.primary,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(
                                Icons.eco_rounded,
                                color: Colors.white,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 10),
                            const Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Food Rescue',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w900,
                                    color: Colors.white,
                                    letterSpacing: -0.3,
                                  ),
                                ),
                                Text(
                                  'Food Waste to Animal Feed',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.primaryBorder,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        TextButton.icon(
                          onPressed: _locating ? null : _activateLocation,
                          style: TextButton.styleFrom(
                            backgroundColor: _userLat != null
                                ? AppColors.primary
                                : Colors.white.withValues(alpha: 0.14),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          icon: _locating
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.my_location_rounded, size: 15),
                          label: Text(
                            _userLat != null ? 'Terdekat Aktif' : 'Terdekat',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _searchCtrl,
                      onChanged: (v) => setState(() => _searchQuery = v),
                      style: const TextStyle(fontSize: 13.5),
                      decoration: InputDecoration(
                        hintText: 'Cari ampas tahu, roti, nama toko, atau daerah...',
                        prefixIcon: const Icon(
                          Icons.search_rounded,
                          color: AppColors.textMuted,
                        ),
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.close_rounded, size: 18),
                                onPressed: () {
                                  _searchCtrl.clear();
                                  setState(() => _searchQuery = '');
                                },
                              )
                            : null,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Kategori Horizontal
            if (categories.isNotEmpty)
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 50,
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                    scrollDirection: Axis.horizontal,
                    itemCount: categories.length + 1,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final isAll = index == 0;
                      final cat = isAll ? null : categories[index - 1];
                      final selected = _selectedCategoryId == cat?.id;

                      return ChoiceChip(
                        label: Text(isAll ? 'Semua' : cat!.name),
                        selected: selected,
                        onSelected: (_) =>
                            setState(() => _selectedCategoryId = cat?.id),
                        selectedColor: AppColors.primary,
                        backgroundColor: Colors.white,
                        labelStyle: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: selected ? Colors.white : AppColors.textPrimary,
                        ),
                        side: BorderSide(
                          color: selected ? AppColors.primary : AppColors.border,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        showCheckmark: false,
                      );
                    },
                  ),
                ),
              ),

            // Filter Cepat Baris Kedua (Kondisi, Urutkan, Hanya Tersedia)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _FilterPill(
                        icon: Icons.swap_vert_rounded,
                        label: switch (_sortBy) {
                          'nearest' => 'Urut: Terdekat',
                          'price_asc' => 'Urut: Termurah',
                          _ => 'Urut: Terbaru',
                        },
                        active: _sortBy != 'newest',
                        onTap: () {
                          setState(() {
                            if (_sortBy == 'newest') {
                              _sortBy = _userLat != null ? 'nearest' : 'price_asc';
                            } else if (_sortBy == 'nearest') {
                              _sortBy = 'price_asc';
                            } else {
                              _sortBy = 'newest';
                            }
                          });
                        },
                      ),
                      const SizedBox(width: 8),
                      _FilterPill(
                        icon: Icons.verified_outlined,
                        label: _selectedCondition == 'all'
                            ? 'Semua Kondisi'
                            : AppFormatters.conditionLabel(_selectedCondition),
                        active: _selectedCondition != 'all',
                        onTap: () => _showConditionPicker(),
                      ),
                      const SizedBox(width: 8),
                      _FilterPill(
                        icon: Icons.check_circle_outline_rounded,
                        label: 'Hanya Siap Diambil',
                        active: _onlyAvailable,
                        onTap: () =>
                            setState(() => _onlyAvailable = !_onlyAvailable),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Konten Katalog
            if (_loading)
              const SliverFillRemaining(
                child: Center(
                  child: CircularProgressIndicator(color: AppColors.primary),
                ),
              )
            else if (_error != null)
              SliverFillRemaining(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.wifi_off_rounded,
                            size: 44, color: AppColors.danger),
                        const SizedBox(height: 10),
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 14),
                        OutlinedButton(
                          onPressed: _loadCatalog,
                          child: const Text('Coba Lagi'),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            else if (foods.isEmpty)
              SliverFillRemaining(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.inventory_2_outlined,
                            size: 46, color: AppColors.textMuted),
                        const SizedBox(height: 10),
                        const Text(
                          'Belum ada bahan pakan yang cocok',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Coba ubah filter atau matikan opsi Hanya Siap Diambil.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton(
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() {
                              _searchQuery = '';
                              _selectedCategoryId = null;
                              _selectedCondition = 'all';
                              _onlyAvailable = false;
                            });
                          },
                          child: const Text('Reset Semua Filter'),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                sliver: SliverList.separated(
                  itemCount: foods.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 14),
                  itemBuilder: (context, index) {
                    final food = foods[index];
                    final dist = AppFormatters.distanceKm(
                      _userLat,
                      _userLng,
                      food.sellerProfile?.latitude,
                      food.sellerProfile?.longitude,
                    );
                    return FoodCard(
                      food: food,
                      distanceKm: dist,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => FoodDetailScreen(
                              food: food,
                              userLat: _userLat,
                              userLng: _userLng,
                              userRole: widget.userRole,
                              onOrderCreated: widget.onOrderCreated,
                            ),
                          ),
                        );
                      },
                      onStoreTap: food.sellerProfile == null
                          ? null
                          : () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => StoreProfileScreen(
                                    sellerId: food.sellerProfile!.id,
                                    initialProfile: food.sellerProfile,
                                  ),
                                ),
                              );
                            },
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _showConditionPicker() {
    const options = [
      ('all', 'Semua Kondisi Fisik'),
      ('layak', 'Layak Pakan'),
      ('segar', 'Segar (Baru Panen / Produksi)'),
      ('fermentasi', 'Bahan Fermentasi'),
      ('kering', 'Bahan Kering'),
      ('basah', 'Bahan Basah / Bubur'),
      ('afkir', 'Afkir / Olahan'),
    ];
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: options
                .map(
                  (opt) => ListTile(
                    title: Text(
                      opt.$2,
                      style: TextStyle(
                        fontWeight: _selectedCondition == opt.$1
                            ? FontWeight.w800
                            : FontWeight.w600,
                      ),
                    ),
                    trailing: _selectedCondition == opt.$1
                        ? const Icon(Icons.check_rounded, color: AppColors.primary)
                        : null,
                    onTap: () {
                      setState(() => _selectedCondition = opt.$1);
                      Navigator.pop(ctx);
                    },
                  ),
                )
                .toList(),
          ),
        ),
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _FilterPill({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: active ? AppColors.primarySoft : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: active ? AppColors.primary : AppColors.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: active ? AppColors.primaryDark : AppColors.textSecondary,
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: active ? AppColors.primaryDark : AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
