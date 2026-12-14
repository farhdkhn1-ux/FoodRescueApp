import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/food_models.dart';
import '../services/food_rescue_service.dart';
import '../theme/app_theme.dart';
import 'account_screen.dart';
import 'catalog_screen.dart';
import 'orders_screen.dart';
import 'store_map_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tabIndex = 0;
  int _ordersRefreshTick = 0;
  CatalogData? _catalogData;
  UserProfile? _userProfile;
  StreamSubscription<AuthState>? _authSub;

  @override
  void initState() {
    super.initState();
    _loadAll();
    _authSub = Supabase.instance.client.auth.onAuthStateChange.listen((_) {
      _loadProfile();
    });
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }

  Future<void> _loadAll() async {
    await Future.wait([_loadCatalog(), _loadProfile()]);
  }

  Future<void> _loadCatalog() async {
    try {
      final data = await FoodRescueService.fetchCatalog();
      if (mounted) setState(() => _catalogData = data);
    } catch (_) {
      // Ditangani oleh CatalogScreen bila error
    }
  }

  Future<void> _loadProfile() async {
    try {
      final profile = await FoodRescueService.fetchCurrentUserProfile();
      if (mounted) setState(() => _userProfile = profile);
    } catch (_) {
      if (mounted) setState(() => _userProfile = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final screens = [
      CatalogScreen(
        initialData: _catalogData,
        onRefreshRequested: _loadCatalog,
        userRole: _userProfile?.role,
        onOrderCreated: () {
          _loadCatalog();
          if (mounted) {
            setState(() => _ordersRefreshTick++);
          }
        },
      ),
      StoreMapScreen(
        stores: _catalogData?.stores ?? const [],
        foods: _catalogData?.foods ?? const [],
      ),
      OrdersScreen(
        profile: _userProfile,
        onAuthChanged: _loadAll,
        refreshTick: _ordersRefreshTick,
      ),
      AccountScreen(
        profile: _userProfile,
        categories: _catalogData?.categories ?? const [],
        onProfileChanged: _loadAll,
      ),
    ];

    return Scaffold(
      body: IndexedStack(
        index: _tabIndex,
        children: screens,
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: NavigationBar(
          selectedIndex: _tabIndex,
          onDestinationSelected: (i) => setState(() => _tabIndex = i),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.eco_outlined),
              selectedIcon: Icon(Icons.eco_rounded, color: AppColors.primary),
              label: 'Jelajah',
            ),
            NavigationDestination(
              icon: Icon(Icons.map_outlined),
              selectedIcon: Icon(Icons.map_rounded, color: AppColors.primary),
              label: 'Peta Toko',
            ),
            NavigationDestination(
              icon: Icon(Icons.receipt_long_outlined),
              selectedIcon:
                  Icon(Icons.receipt_long_rounded, color: AppColors.primary),
              label: 'Pesanan',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline_rounded),
              selectedIcon:
                  Icon(Icons.person_rounded, color: AppColors.primary),
              label: 'Akun',
            ),
          ],
        ),
      ),
    );
  }
}
