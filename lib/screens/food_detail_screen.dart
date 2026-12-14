import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/food_models.dart';
import '../services/food_rescue_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/payment_sheet.dart';
import 'auth_screen.dart';
import 'store_profile_screen.dart';

class FoodDetailScreen extends StatefulWidget {
  final FoodItem food;
  final double? userLat;
  final double? userLng;
  final String? userRole;
  final VoidCallback? onOrderCreated;

  const FoodDetailScreen({
    super.key,
    required this.food,
    this.userLat,
    this.userLng,
    this.userRole,
    this.onOrderCreated,
  });

  @override
  State<FoodDetailScreen> createState() => _FoodDetailScreenState();
}

class _FoodDetailScreenState extends State<FoodDetailScreen> {
  final TextEditingController _addressCtrl = TextEditingController();
  int _qty = 1;
  late String _pickupMethod;
  bool _submitting = false;
  late int _remainingStock;

  @override
  void initState() {
    super.initState();
    _remainingStock = widget.food.quantity;
    _pickupMethod =
        widget.food.pickupMethod == 'delivery' ? 'delivery' : 'pickup';
  }

  @override
  void dispose() {
    _addressCtrl.dispose();
    super.dispose();
  }

  Future<void> _openGoogleMaps(SellerPublicProfile store) async {
    if (!store.hasCoordinates) return;
    final uri = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=${store.latitude},${store.longitude}',
    );
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _submitOrder() async {
    if (FoodRescueService.currentUser == null) {
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const AuthScreen()),
      );
      if (!mounted) return;
      setState(() {});
      return;
    }

    if (_pickupMethod == 'delivery' && _addressCtrl.text.trim().length < 5) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Masukkan alamat lengkap kandang/peternakan Anda (min. 5 karakter).',
          ),
        ),
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      final result = await FoodRescueService.createOrderAtomic(
        foodId: widget.food.id,
        quantity: _qty,
        pickupMethod: _pickupMethod,
        shippingAddress: _pickupMethod == 'delivery' ? _addressCtrl.text : null,
      );

      if (!mounted) return;
      setState(() {
        _remainingStock = (_remainingStock - _qty).clamp(0, _remainingStock);
        if (_qty > _remainingStock && _remainingStock > 0) {
          _qty = _remainingStock;
        }
      });
      widget.onOrderCreated?.call();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.primary,
          content: Text('Pesanan #${result.orderId} berhasil diajukan!'),
        ),
      );

      if (!widget.food.isDonation && result.totalAmount > 0) {
        await showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          backgroundColor: Colors.transparent,
          builder: (_) => PaymentSheet(
            orderId: result.orderId,
            totalAmount: result.totalAmount,
            itemName: widget.food.name,
            onPaid: (_, _) => widget.onOrderCreated?.call(),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.danger,
          content: Text('Gagal mengajukan pesanan: $e'),
        ),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final food = widget.food;
    final store = food.sellerProfile;
    final distKm = AppFormatters.distanceKm(
      widget.userLat,
      widget.userLng,
      store?.latitude,
      store?.longitude,
    );
    final totalPrice = food.isDonation ? 0.0 : food.price * _qty;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail Bahan Pakan'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        children: [
          // Banner kedaluwarsa / habis
          if (!food.isAvailable)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.dangerSoft,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFECACA)),
              ),
              child: Text(
                food.isExpired
                    ? 'Batas waktu pengambilan bahan pakan ini telah berakhir.'
                    : 'Stok bahan pakan ini sedang habis.',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.danger,
                ),
              ),
            ),

          // Foto Produk
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: AspectRatio(
              aspectRatio: 16 / 10,
              child: food.imageUrl != null
                  ? Image.network(
                      food.imageUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => _fallbackHero(),
                    )
                  : _fallbackHero(),
            ),
          ),
          const SizedBox(height: 14),

          // Judul, Harga & Badges
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      _Badge(
                        text: food.categoryName,
                        bg: AppColors.background,
                        fg: AppColors.textPrimary,
                      ),
                      _Badge(
                        text: AppFormatters.conditionLabel(food.condition),
                        bg: AppColors.skySoft,
                        fg: AppColors.sky,
                      ),
                      _Badge(
                        text: food.isDonation ? 'Donasi Gratis' : 'Komersial',
                        bg: food.isDonation
                            ? AppColors.accentAmberSoft
                            : AppColors.primarySoft,
                        fg: food.isDonation
                            ? AppColors.accentAmber
                            : AppColors.primaryDark,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    food.name,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    food.isDonation
                        ? 'GRATIS (Donasi Peternak)'
                        : '${AppFormatters.rupiah(food.price)} / ${food.unit}',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: AppColors.primary,
                    ),
                  ),
                  const Divider(height: 22),
                  _InfoRow(
                    label: 'Stok Tersedia',
                    value: '${food.quantity} ${food.unit}',
                  ),
                  _InfoRow(
                    label: 'Rekomendasi Ternak',
                    value: food.targetLivestock?.isNotEmpty == true
                        ? food.targetLivestock!
                        : 'Semua Ternak',
                  ),
                  _InfoRow(
                    label: 'Metode Penyerahan',
                    value: AppFormatters.pickupLabel(food.pickupMethod),
                  ),
                  _InfoRow(
                    label: 'Batas Pengambilan',
                    value: AppFormatters.shortDateWib(food.availableUntil),
                  ),
                  if (food.description.isNotEmpty) ...[
                    const Divider(height: 22),
                    const Text(
                      'Deskripsi & Catatan Pakan',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      food.description,
                      style: const TextStyle(
                        fontSize: 13,
                        height: 1.45,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),

          // Kartu Lokasi Toko Penjemputan ala Shopee
          if (store != null) ...[
            const SizedBox(height: 14),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Lokasi Penjemputan Toko',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (distKm != null)
                          _Badge(
                            text: AppFormatters.formatDistance(distKm),
                            bg: AppColors.primarySoft,
                            fg: AppColors.primaryDark,
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      store.storeName,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primaryDark,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      store.address?.isNotEmpty == true
                          ? store.address!
                          : 'Alamat penjemputan belum dilengkapi penjual.',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    if (store.phone != null && store.phone!.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Kontak Usaha: ${store.phone}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => StoreProfileScreen(
                                    sellerId: store.id,
                                    initialProfile: store,
                                  ),
                                ),
                              );
                            },
                            icon: const Icon(Icons.storefront_rounded, size: 16),
                            label: const Text('Kunjungi Toko'),
                          ),
                        ),
                        if (store.hasCoordinates) ...[
                          const SizedBox(width: 8),
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: () => _openGoogleMaps(store),
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                minimumSize: const Size(0, 44),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              icon: const Icon(Icons.directions_rounded, size: 16),
                              label: const Text(
                                'Google Maps',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],

          // Form Pengajuan Pesanan
          if (food.isAvailable) ...[
            const SizedBox(height: 14),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Atur Pengajuan Bahan Pakan',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Jumlah (${food.unit})',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Row(
                          children: [
                            IconButton.outlined(
                              onPressed: _qty > 1
                                  ? () => setState(() => _qty--)
                                  : null,
                              icon: const Icon(Icons.remove_rounded, size: 18),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 14),
                              child: Text(
                                '$_qty',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            IconButton.outlined(
                              onPressed: _qty < food.quantity
                                  ? () => setState(() => _qty++)
                                  : null,
                              icon: const Icon(Icons.add_rounded, size: 18),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Metode Pengambilan',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: ChoiceChip(
                            label: const Text('Ambil di Toko'),
                            selected: _pickupMethod == 'pickup',
                            onSelected: food.pickupMethod == 'delivery'
                                ? null
                                : (_) =>
                                    setState(() => _pickupMethod = 'pickup'),
                            selectedColor: AppColors.primarySoft,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ChoiceChip(
                            label: const Text('Antar Kurir'),
                            selected: _pickupMethod == 'delivery',
                            onSelected: food.pickupMethod == 'pickup'
                                ? null
                                : (_) =>
                                    setState(() => _pickupMethod = 'delivery'),
                            selectedColor: AppColors.primarySoft,
                          ),
                        ),
                      ],
                    ),
                    if (_pickupMethod == 'delivery') ...[
                      const SizedBox(height: 12),
                      TextField(
                        controller: _addressCtrl,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Alamat Tujuan Peternakan / Kandang',
                          hintText: 'Masukkan alamat lengkap untuk pengantaran kurir...',
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ],
      ),

      // Sticky Bottom Checkout Bar ala Shopee
      bottomNavigationBar: Container(
        padding: EdgeInsets.fromLTRB(
          16,
          12,
          16,
          MediaQuery.of(context).padding.bottom + 12,
        ),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: Row(
          children: [
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'TOTAL',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textMuted,
                  ),
                ),
                Text(
                  food.isDonation ? 'GRATIS' : AppFormatters.rupiah(totalPrice),
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Builder(
                builder: (context) {
                  final currentUser = FoodRescueService.currentUser;
                  final isOwnListing =
                      currentUser != null && currentUser.id == food.sellerId;
                  final isBlockedRole = widget.userRole != null &&
                      widget.userRole != 'buyer' &&
                      widget.userRole != 'admin';
                  final canOrder = food.isAvailable &&
                      _remainingStock > 0 &&
                      !isOwnListing &&
                      !isBlockedRole;
                  return ElevatedButton(
                    onPressed: (!canOrder || _submitting) ? null : _submitOrder,
                    child: _submitting
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Text(
                            currentUser == null
                                ? 'Masuk untuk Mengajukan'
                                : isOwnListing
                                    ? 'Listing Milik Anda'
                                    : isBlockedRole
                                        ? 'Khusus Akun Peternak (Buyer)'
                                        : _remainingStock <= 0
                                            ? 'Stok Habis'
                                            : (food.isDonation
                                                ? 'Ajukan Donasi Sekarang'
                                                : 'Pesan & Bayar Sekarang'),
                          ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _fallbackHero() {
    return Container(
      color: AppColors.primarySoft,
      alignment: Alignment.center,
      child: const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.eco_rounded, size: 46, color: AppColors.primary),
          SizedBox(height: 6),
          Text(
            'Food Rescue • Food Waste to Animal Feed',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: AppColors.primaryDark,
            ),
          ),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  final String text;
  final Color bg;
  final Color fg;

  const _Badge({required this.text, required this.bg, required this.fg});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
