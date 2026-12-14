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
  final int refreshTick;

  const OrdersScreen({
    super.key,
    required this.profile,
    required this.onAuthChanged,
    this.refreshTick = 0,
  });

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  List<OrderModel> _orders = [];
  bool _loading = true;
  String _filter = 'all';
  final Map<int, ({String ref, String status, String method})> _paymentOverrides = {};

  @override
  void initState() {
    super.initState();
    _loadOrders();
  }

  @override
  void didUpdateWidget(covariant OrdersScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.profile?.id != widget.profile?.id ||
        oldWidget.refreshTick != widget.refreshTick) {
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
    final isCourier = role == 'courier';

    final roleOrders = isCourier
        ? _orders
            .where(
              (o) =>
                  o.pickupMethod == 'delivery' &&
                  (o.status == 'confirmed' || o.status == 'completed'),
            )
            .toList()
        : _orders;

    final filtered = roleOrders.where((o) {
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
              children: (isCourier
                      ? [
                          ('all', 'Semua (${roleOrders.length})'),
                          ('confirmed', 'Perlu Diantar'),
                          ('completed', 'Selesai'),
                        ]
                      : [
                          ('all', 'Semua (${roleOrders.length})'),
                          ('pending', 'Menunggu'),
                          ('confirmed', 'Diproses'),
                          ('completed', 'Selesai'),
                          ('cancelled', 'Batal'),
                        ])
                  .map((item) {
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
                              final override = _paymentOverrides[o.id];
                              final effectivePaymentStatus =
                                  override?.status ?? o.paymentStatus ?? 'unpaid';
                              final effectivePaymentMethod =
                                  override?.method ?? o.paymentMethod;
                              final isPaid = effectivePaymentStatus == 'paid';
                              final currentUserId =
                                  FoodRescueService.currentUser?.id;
                              final ownsOrderAsSeller = role == 'admin' ||
                                  (role == 'seller' &&
                                      o.items.any(
                                        (it) => it.sellerId == currentUserId,
                                      ));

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
                                      if (o.items.isNotEmpty)
                                        Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: o.items
                                              .map(
                                                (it) => Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                    bottom: 2,
                                                  ),
                                                  child: Text(
                                                    '${it.foodName} • ${it.quantity} ${it.unit}',
                                                    style: const TextStyle(
                                                      fontSize: 13.5,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                    ),
                                                  ),
                                                ),
                                              )
                                              .toList(),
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
                                      if (o.pickupMethod == 'delivery' &&
                                          o.shippingAddress != null &&
                                          o.shippingAddress!.trim().isNotEmpty) ...[
                                        const SizedBox(height: 6),
                                        Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            const Icon(
                                              Icons.local_shipping_outlined,
                                              size: 15,
                                              color: AppColors.sky,
                                            ),
                                            const SizedBox(width: 6),
                                            Expanded(
                                              child: Text(
                                                'Tujuan Kandang: ${o.shippingAddress}',
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                  color: AppColors.textPrimary,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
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
                                            _PaymentStatusChip(
                                              status: effectivePaymentStatus,
                                              method: effectivePaymentMethod,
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
                                              o.buyerId == currentUserId)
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
                                                    onPaid: (ref, method) {
                                                      setState(() {
                                                        _paymentOverrides[o.id] = (
                                                          ref: ref,
                                                          status: method == 'cod'
                                                              ? 'pending'
                                                              : 'paid',
                                                          method: method,
                                                        );
                                                      });
                                                      _loadOrders();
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
                                              label: Text(
                                                effectivePaymentStatus ==
                                                            'pending' &&
                                                        effectivePaymentMethod ==
                                                            'cod'
                                                    ? 'Ubah Metode Bayar'
                                                    : 'Bayar Sekarang',
                                              ),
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
                                          if (o.pickupMethod == 'delivery' &&
                                              o.shippingAddress != null &&
                                              o.shippingAddress!
                                                  .trim()
                                                  .isNotEmpty)
                                            OutlinedButton.icon(
                                              onPressed: () async {
                                                final q = Uri.encodeComponent(
                                                  o.shippingAddress!.trim(),
                                                );
                                                await launchUrl(
                                                  Uri.parse(
                                                    'https://www.google.com/maps/search/?api=1&query=$q',
                                                  ),
                                                  mode: LaunchMode
                                                      .externalApplication,
                                                );
                                              },
                                              icon: const Icon(
                                                Icons.location_on_outlined,
                                                size: 16,
                                                color: AppColors.sky,
                                              ),
                                              label: const Text('Rute Kandang'),
                                            ),
                                          if (ownsOrderAsSeller &&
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
                                          if (ownsOrderAsSeller &&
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
                                          if ((o.status == 'pending' &&
                                                  (o.buyerId == currentUserId ||
                                                      ownsOrderAsSeller)) ||
                                              (o.status == 'confirmed' &&
                                                  ownsOrderAsSeller))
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

class _PaymentStatusChip extends StatelessWidget {
  final String status;
  final String? method;

  const _PaymentStatusChip({required this.status, this.method});

  @override
  Widget build(BuildContext context) {
    final (label, bg, fg) = switch (status) {
      'paid' => ('Lunas', AppColors.primarySoft, AppColors.primaryDark),
      'pending' => (
          method == 'cod' ? 'Menunggu COD' : 'Menunggu Bayar',
          AppColors.skySoft,
          AppColors.sky,
        ),
      'failed' => ('Bayar Gagal', AppColors.dangerSoft, AppColors.danger),
      'expired' => ('Kedaluwarsa', AppColors.background, AppColors.textSecondary),
      'not_required' => ('Gratis', AppColors.primarySoft, AppColors.primaryDark),
      _ => ('Belum Dibayar', AppColors.accentAmberSoft, AppColors.accentAmber),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: fg),
      ),
    );
  }
}
