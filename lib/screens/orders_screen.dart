import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/food_models.dart';
import '../services/food_rescue_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/payment_sheet.dart';
import 'auth_screen.dart';
import 'store_profile_screen.dart';

class OrdersScreen extends StatefulWidget {
  final UserProfile? profile;
  final VoidCallback onAuthChanged;

  const OrdersScreen({
    super.key,
    required this.profile,
    required this.onAuthChanged,
  });

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  List<OrderModel> _orders = [];
  bool _loading = true;
  String _filter = 'all';
  final Map<int, String> _paidRefs = {};

  @override
  void initState() {
    super.initState();
    _loadOrders();
  }

  @override
  void didUpdateWidget(covariant OrdersScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.profile?.id != widget.profile?.id) {
      _loadOrders();
    }
  }

  Future<void> _loadOrders() async {
    if (FoodRescueService.currentUser == null) {
      setState(() {
        _orders = [];
        _loading = false;
      });
      return;
    }
    setState(() => _loading = true);
    try {
      final list = await FoodRescueService.fetchOrders();
      if (mounted) {
        setState(() {
          _orders = list;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _updateStatus(int orderId, String targetStatus) async {
    try {
      await FoodRescueService.updateOrderStatus(
        orderId: orderId,
        targetStatus: targetStatus,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.primary,
          content: Text(
            targetStatus == 'confirmed'
                ? 'Pesanan #$orderId dikonfirmasi!'
                : 'Pesanan #$orderId ditandai selesai!',
          ),
        ),
      );
      await _loadOrders();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(backgroundColor: AppColors.danger, content: Text('$e')),
        );
      }
    }
  }

  Future<void> _cancelOrder(int orderId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Batalkan Pesanan #$orderId?'),
        content: const Text(
          'Stok bahan pakan akan otomatis dipulihkan kembali ke katalog.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Kembali'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            child: const Text('Ya, Batalkan'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await FoodRescueService.cancelOrderAtomic(orderId: orderId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Pesanan #$orderId dibatalkan & stok dipulihkan.')),
      );
      await _loadOrders();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(backgroundColor: AppColors.danger, content: Text('$e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (FoodRescueService.currentUser == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Pesanan & Distribusi')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.receipt_long_rounded,
                  size: 56,
                  color: AppColors.primary,
                ),
                const SizedBox(height: 12),
                const Text(
                  'Masuk untuk Melihat Pesanan',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Pantau status permohonan bahan pakan, bayar via QRIS/VA, dan buka rute penjemputan.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: 220,
                  child: ElevatedButton(
                    onPressed: () async {
                      final ok = await Navigator.push<bool>(
                        context,
                        MaterialPageRoute(builder: (_) => const AuthScreen()),
                      );
                      if (ok == true) {
                        widget.onAuthChanged();
                        _loadOrders();
                      }
                    },
                    child: const Text('Masuk / Daftar'),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final role = widget.profile?.role ?? 'buyer';
    final isSellerOrAdmin = role == 'seller' || role == 'admin';

    final filtered = _orders.where((o) {
      if (_filter == 'all') return true;
      return o.status == _filter;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(
          role == 'courier'
              ? 'Tugas Pengantaran Kurir'
              : isSellerOrAdmin
                  ? 'Kelola Pesanan Masuk'
                  : 'Pesanan Bahan Pakan',
        ),
      ),
      body: Column(
        children: [
          // Filter Chips Status
          SizedBox(
            height: 48,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              scrollDirection: Axis.horizontal,
              children: [
                ('all', 'Semua (${_orders.length})'),
                ('pending', 'Menunggu'),
                ('confirmed', 'Diproses'),
                ('completed', 'Selesai'),
                ('cancelled', 'Batal'),
              ].map((item) {
                final active = _filter == item.$1;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(item.$2),
                    selected: active,
                    onSelected: (_) => setState(() => _filter = item.$1),
                    selectedColor: AppColors.primary,
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: active ? Colors.white : AppColors.textPrimary,
                    ),
                    showCheckmark: false,
                  ),
                );
              }).toList(),
            ),
          ),

          Expanded(
            child: _loading
                ? const Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  )
                : RefreshIndicator(
                    color: AppColors.primary,
                    onRefresh: _loadOrders,
                    child: filtered.isEmpty
                        ? ListView(
                            children: const [
                              SizedBox(height: 90),
                              Icon(Icons.inbox_outlined,
                                  size: 48, color: AppColors.textMuted),
                              SizedBox(height: 10),
                              Center(
                                child: Text(
                                  'Belum ada pesanan pada status ini.',
                                  style: TextStyle(
                                    color: AppColors.textSecondary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.all(16),
                            itemCount: filtered.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 12),
                            itemBuilder: (context, index) {
                              final o = filtered[index];
                              final firstItem =
                                  o.items.isNotEmpty ? o.items.first : null;
                              final isPaid = o.paymentStatus == 'paid' ||
                                  _paidRefs.containsKey(o.id);

                              return Card(
                                child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            'Pesanan #${o.id}',
                                            style: const TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w900,
                                              color: AppColors.primaryDark,
                                            ),
                                          ),
                                          _OrderStatusBadge(status: o.status),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        AppFormatters.shortDateWib(o.createdAt),
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: AppColors.textMuted,
                                        ),
                                      ),
                                      const Divider(height: 18),
                                      if (firstItem != null)
                                        Text(
                                          '${firstItem.foodName} • ${firstItem.quantity} ${firstItem.unit}',
                                          style: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      const SizedBox(height: 6),
                                      if (o.sellerProfile != null)
                                        InkWell(
                                          onTap: () {
                                            Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                builder: (_) =>
                                                    StoreProfileScreen(
                                                  sellerId: o.sellerProfile!.id,
                                                  initialProfile:
                                                      o.sellerProfile,
                                                ),
                                              ),
                                            );
                                          },
                                          child: Row(
                                            children: [
                                              const Icon(
                                                Icons.storefront_rounded,
                                                size: 15,
                                                color: AppColors.primary,
                                              ),
                                              const SizedBox(width: 6),
                                              Expanded(
                                                child: Text(
                                                  '${o.sellerProfile!.storeName} — ${o.sellerProfile!.address ?? "Lokasi terdaftar"}',
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                    color:
                                                        AppColors.textSecondary,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      const SizedBox(height: 10),
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            o.isDonation
                                                ? 'GRATIS (Donasi)'
                                                : AppFormatters.rupiah(
                                                    o.totalAmount,
                                                  ),
                                            style: const TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w900,
                                              color: AppColors.primary,
                                            ),
                                          ),
                                          if (!o.isDonation)
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 8,
                                                vertical: 3,
                                              ),
                                              decoration: BoxDecoration(
                                                color: isPaid
                                                    ? AppColors.primarySoft
                                                    : AppColors.accentAmberSoft,
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                              ),
                                              child: Text(
                                                isPaid
                                                    ? 'Lunas'
                                                    : 'Belum Dibayar',
                                                style: TextStyle(
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.w800,
                                                  color: isPaid
                                                      ? AppColors.primaryDark
                                                      : AppColors.accentAmber,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 12),

                                      // Tombol Aksi Sesuai Role & Status
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 8,
                                        children: [
                                          if (!o.isDonation &&
                                              o.status != 'cancelled' &&
                                              !isPaid &&
                                              o.buyerId ==
                                                  FoodRescueService
                                                      .currentUser?.id)
                                            FilledButton.icon(
                                              onPressed: () {
                                                showModalBottomSheet<void>(
                                                  context: context,
                                                  isScrollControlled: true,
                                                  backgroundColor:
                                                      Colors.transparent,
                                                  builder: (_) => PaymentSheet(
                                                    orderId: o.id,
                                                    totalAmount: o.totalAmount,
                                                    itemName:
                                                        firstItem?.foodName ??
                                                            'Pesanan #${o.id}',
                                                    onPaid: (ref, _) {
                                                      setState(() =>
                                                          _paidRefs[o.id] =
                                                              ref);
                                                    },
                                                  ),
                                                );
                                              },
                                              style: FilledButton.styleFrom(
                                                backgroundColor:
                                                    AppColors.primary,
                                              ),
                                              icon: const Icon(
                                                Icons.qr_code_rounded,
                                                size: 16,
                                              ),
                                              label:
                                                  const Text('Bayar Sekarang'),
                                            ),
                                          if (o.sellerProfile?.hasCoordinates ==
                                              true)
                                            OutlinedButton.icon(
                                              onPressed: () async {
                                                final s = o.sellerProfile!;
                                                await launchUrl(
                                                  Uri.parse(
                                                    'https://www.google.com/maps/search/?api=1&query=${s.latitude},${s.longitude}',
                                                  ),
                                                  mode: LaunchMode
                                                      .externalApplication,
                                                );
                                              },
                                              icon: const Icon(
                                                Icons.directions_rounded,
                                                size: 16,
                                              ),
                                              label: const Text('Rute Toko'),
                                            ),
                                          if (isSellerOrAdmin &&
                                              o.status == 'pending')
                                            FilledButton(
                                              onPressed: () => _updateStatus(
                                                o.id,
                                                'confirmed',
                                              ),
                                              style: FilledButton.styleFrom(
                                                backgroundColor: AppColors.sky,
                                              ),
                                              child: const Text('Konfirmasi'),
                                            ),
                                          if (isSellerOrAdmin &&
                                              o.status == 'confirmed')
                                            FilledButton(
                                              onPressed: () => _updateStatus(
                                                o.id,
                                                'completed',
                                              ),
                                              style: FilledButton.styleFrom(
                                                backgroundColor:
                                                    AppColors.primary,
                                              ),
                                              child: const Text('Selesaikan'),
                                            ),
                                          if (o.status == 'pending')
                                            OutlinedButton(
                                              onPressed: () =>
                                                  _cancelOrder(o.id),
                                              style: OutlinedButton.styleFrom(
                                                foregroundColor:
                                                    AppColors.danger,
                                                side: const BorderSide(
                                                  color: Color(0xFFFECACA),
                                                ),
                                              ),
                                              child: const Text('Batalkan'),
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _OrderStatusBadge extends StatelessWidget {
  final String status;

  const _OrderStatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    final (label, bg, fg) = switch (status) {
      'pending' => (
          'Menunggu',
          AppColors.accentAmberSoft,
          AppColors.accentAmber
        ),
      'confirmed' => ('Diproses', AppColors.skySoft, AppColors.sky),
      'completed' => ('Selesai', AppColors.primarySoft, AppColors.primaryDark),
      'cancelled' => ('Dibatalkan', AppColors.dangerSoft, AppColors.danger),
      _ => (status, AppColors.background, AppColors.textSecondary),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: fg),
      ),
    );
  }
}
