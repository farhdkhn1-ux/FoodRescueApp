import 'package:flutter/material.dart';
import '../models/food_models.dart';
import '../services/food_rescue_service.dart';
import '../theme/app_theme.dart';
import '../widgets/map_location_picker.dart';
import 'auth_screen.dart';

class AccountScreen extends StatefulWidget {
  final UserProfile? profile;
  final List<FoodCategory> categories;
  final VoidCallback onProfileChanged;

  const AccountScreen({
    super.key,
    required this.profile,
    required this.categories,
    required this.onProfileChanged,
  });

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  AdminOverviewData? _adminOverview;
  bool _loadingAdmin = false;

  @override
  void initState() {
    super.initState();
    if (widget.profile?.role == 'admin') {
      _loadAdminStats();
    }
  }

  @override
  void didUpdateWidget(covariant AccountScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.profile?.role == 'admin' &&
        oldWidget.profile?.role != 'admin') {
      _loadAdminStats();
    }
  }

  Future<void> _loadAdminStats() async {
    setState(() => _loadingAdmin = true);
    try {
      final data = await FoodRescueService.fetchAdminOverview();
      if (mounted) {
        setState(() {
          _adminOverview = data;
          _loadingAdmin = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingAdmin = false);
    }
  }

  Future<void> _openStoreProfileEditor(UserProfile user) async {
    final storeCtrl = TextEditingController(text: user.storeName ?? '');
    final phoneCtrl = TextEditingController(text: user.phone ?? '');
    final addrCtrl = TextEditingController(text: user.address ?? '');
    double? lat = user.latitude;
    double? lng = user.longitude;
    bool isPhonePublic = user.isPhonePublic;
    bool saving = false;

    try {
      await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            18,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Atur Profil Toko & Lokasi Penjemputan',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: storeCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Nama Toko / Usaha Sumber Bahan',
                    hintText: 'Contoh: Bakery Nusantara / Warung Berkah',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Nomor Telepon / WhatsApp Usaha',
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Tampilkan nomor telepon ke peternak terdaftar',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                  value: isPhonePublic,
                  activeThumbColor: AppColors.primary,
                  onChanged: (v) => setSheetState(() => isPhonePublic = v),
                ),
                TextField(
                  controller: addrCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Alamat Lengkap Penjemputan',
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await Navigator.push<PickedLocationResult>(
                      ctx,
                      MaterialPageRoute(
                        builder: (_) => MapLocationPickerScreen(
                          initialLat: lat,
                          initialLng: lng,
                          initialAddress: addrCtrl.text,
                        ),
                      ),
                    );
                    if (picked != null && ctx.mounted) {
                      setSheetState(() {
                        lat = picked.latitude;
                        lng = picked.longitude;
                        if (picked.address != null &&
                            picked.address!.isNotEmpty) {
                          addrCtrl.text = picked.address!;
                        }
                      });
                    }
                  },
                  icon: const Icon(Icons.map_rounded, color: AppColors.primary),
                  label: Text(
                    lat != null && lng != null
                        ? 'Pin Peta: ${lat!.toStringAsFixed(4)}, ${lng!.toStringAsFixed(4)} (Ubah)'
                        : 'Pilih Titik Pin di Peta (ala Shopee)',
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: saving
                      ? null
                      : () async {
                          if (storeCtrl.text.trim().isEmpty ||
                              addrCtrl.text.trim().length < 5 ||
                              lat == null ||
                              lng == null) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Lengkapi nama toko, alamat, dan titik pin peta terlebih dahulu.',
                                ),
                              ),
                            );
                            return;
                          }
                          setSheetState(() => saving = true);
                          try {
                            await FoodRescueService.updateStoreProfile(
                              storeName: storeCtrl.text,
                              phone: phoneCtrl.text,
                              isPhonePublic: isPhonePublic,
                              address: addrCtrl.text,
                              latitude: lat!,
                              longitude: lng!,
                            );
                            if (!ctx.mounted) return;
                            Navigator.pop(ctx);
                            widget.onProfileChanged();
                            if (!mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                backgroundColor: AppColors.primary,
                                content: Text(
                                  'Profil toko & koordinat peta berhasil disimpan!',
                                ),
                              ),
                            );
                          } catch (e) {
                            if (ctx.mounted) {
                              setSheetState(() => saving = false);
                            }
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  backgroundColor: AppColors.danger,
                                  content: Text('Gagal menyimpan: $e'),
                                ),
                              );
                            }
                          }
                        },
                  child: Text(saving ? 'Menyimpan...' : 'Simpan Profil Toko'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    } finally {
      storeCtrl.dispose();
      phoneCtrl.dispose();
      addrCtrl.dispose();
    }
  }

  Future<void> _openCreateFoodSheet() async {
    final user = widget.profile;
    if (user != null && user.role == 'seller' && !user.isStoreComplete) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.accentAmber,
          content: Text(
            'Lengkapi profil toko, alamat, dan titik GPS terlebih dahulu sebelum menerbitkan bahan pakan.',
          ),
        ),
      );
      return;
    }
    if (widget.categories.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.danger,
          content: Text('Daftar kategori belum termuat. Tarik untuk menyegarkan data.'),
        ),
      );
      return;
    }

    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final priceCtrl = TextEditingController(text: '5000');
    final qtyCtrl = TextEditingController(text: '10');
    final livestockCtrl = TextEditingController(text: 'Semua Ternak');

    int selectedCat = widget.categories.first.id;
    String type = 'sale';
    String condition = 'layak';
    String pickupMethod = 'both';
    bool saving = false;

    try {
      await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            18,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Tambah Bahan Pakan Ternak',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Nama Bahan Pakan',
                    hintText: 'Contoh: Ampas Tahu Segar / Sisa Roti Tawar',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: descCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Deskripsi & Kondisi Bahan',
                  ),
                ),
                const SizedBox(height: 10),
                if (widget.categories.isNotEmpty)
                  DropdownButtonFormField<int>(
                    initialValue: selectedCat,
                    decoration: const InputDecoration(labelText: 'Kategori'),
                    items: widget.categories
                        .map(
                          (c) => DropdownMenuItem(
                            value: c.id,
                            child: Text(c.name),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setSheetState(() => selectedCat = v);
                    },
                  ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: type,
                        decoration: const InputDecoration(labelText: 'Tipe'),
                        items: const [
                          DropdownMenuItem(value: 'sale', child: Text('Dijual')),
                          DropdownMenuItem(
                            value: 'donation',
                            child: Text('Donasi Gratis'),
                          ),
                        ],
                        onChanged: (v) {
                          if (v != null) setSheetState(() => type = v);
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: condition,
                        decoration: const InputDecoration(labelText: 'Kondisi'),
                        items: const [
                          DropdownMenuItem(value: 'layak', child: Text('Layak / Segar')),
                          DropdownMenuItem(value: 'fermentasi', child: Text('Fermentasi')),
                          DropdownMenuItem(value: 'kering', child: Text('Kering')),
                          DropdownMenuItem(value: 'basah', child: Text('Basah / Bubur')),
                          DropdownMenuItem(value: 'afkir', child: Text('Afkir / Olahan')),
                        ],
                        onChanged: (v) {
                          if (v != null) setSheetState(() => condition = v);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    if (type == 'sale') ...[
                      Expanded(
                        child: TextField(
                          controller: priceCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Harga / kg (Rp)',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: TextField(
                        controller: qtyCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Stok (kg)',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: livestockCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Target Hewan Ternak',
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: pickupMethod,
                  decoration: const InputDecoration(labelText: 'Metode Penyerahan'),
                  items: const [
                    DropdownMenuItem(value: 'both', child: Text('Pickup & Delivery')),
                    DropdownMenuItem(value: 'pickup', child: Text('Ambil di Toko')),
                    DropdownMenuItem(value: 'delivery', child: Text('Antar Kurir')),
                  ],
                  onChanged: (v) {
                    if (v != null) setSheetState(() => pickupMethod = v);
                  },
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: saving
                      ? null
                      : () async {
                          final trimmedName = nameCtrl.text.trim();
                          final parsedPrice = double.tryParse(priceCtrl.text.trim()) ?? 0;
                          final parsedQty = int.tryParse(qtyCtrl.text.trim()) ?? 0;
                          if (trimmedName.length < 2) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Nama bahan pakan minimal 2 karakter.'),
                              ),
                            );
                            return;
                          }
                          if (type == 'sale' && parsedPrice <= 0) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Harga bahan komersial harus lebih dari Rp 0.'),
                              ),
                            );
                            return;
                          }
                          if (parsedQty <= 0) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Jumlah stok bahan pakan minimal 1.'),
                              ),
                            );
                            return;
                          }
                          setSheetState(() => saving = true);
                          try {
                            await FoodRescueService.createFoodListing(
                              name: trimmedName,
                              description: descCtrl.text.trim().isEmpty
                                  ? 'Bahan pakan ternak berkualitas dari sumber terdaftar.'
                                  : descCtrl.text,
                              categoryId: selectedCat,
                              type: type,
                              price: type == 'donation' ? 0 : parsedPrice,
                              quantity: parsedQty,
                              unit: 'kg',
                              condition: condition,
                              targetLivestock: livestockCtrl.text,
                              pickupMethod: pickupMethod,
                              availableUntil:
                                  DateTime.now().add(const Duration(days: 3)),
                            );
                            if (!ctx.mounted) return;
                            Navigator.pop(ctx);
                            widget.onProfileChanged();
                            if (!mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                backgroundColor: AppColors.primary,
                                content: Text(
                                  'Listing bahan pakan berhasil diterbitkan!',
                                ),
                              ),
                            );
                          } catch (e) {
                            if (ctx.mounted) {
                              setSheetState(() => saving = false);
                            }
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  backgroundColor: AppColors.danger,
                                  content: Text('Gagal menerbitkan: $e'),
                                ),
                              );
                            }
                          }
                        },
                  child: Text(saving ? 'Menerbitkan...' : 'Terbitkan Bahan Pakan'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    } finally {
      nameCtrl.dispose();
      descCtrl.dispose();
      priceCtrl.dispose();
      qtyCtrl.dispose();
      livestockCtrl.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.profile;

    if (user == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Akun Saya')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    color: AppColors.primarySoft,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Icon(
                    Icons.person_outline_rounded,
                    size: 36,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Masuk ke Food Rescue',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Kelola pesanan bahan pakan, atur profil toko & pin peta, atau pantau distribusi.',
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
                      if (ok == true) widget.onProfileChanged();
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

    final roleLabel = switch (user.role) {
      'admin' => 'Administrator',
      'seller' => 'Sumber Bahan (Seller)',
      'courier' => 'Kurir Pakan',
      _ => 'Peternak (Buyer)',
    };

    return Scaffold(
      appBar: AppBar(title: const Text('Akun & Area Kerja')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Kartu Identitas Pengguna
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      (user.name.trim().isEmpty
                              ? 'FR'
                              : user.name
                                  .trim()
                                  .substring(
                                    0,
                                    user.name.trim().length >= 2 ? 2 : 1,
                                  ))
                          .toUpperCase(),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user.name,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          user.email,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primarySoft,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            roleLabel,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: AppColors.primaryDark,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Area Kerja Seller / Admin
          if (user.role == 'seller' || user.role == 'admin') ...[
            const SizedBox(height: 14),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(
                      Icons.storefront_rounded,
                      color: AppColors.primary,
                    ),
                    title: const Text(
                      'Profil Toko & Pin Lokasi Peta',
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                    ),
                    subtitle: Text(
                      user.isStoreComplete
                          ? '${user.storeName} • ${user.address}'
                          : 'Belum lengkap — ketuk untuk atur pin peta',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => _openStoreProfileEditor(user),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(
                      Icons.add_circle_outline_rounded,
                      color: AppColors.primary,
                    ),
                    title: const Text(
                      'Tambah Listing Bahan Pakan Baru',
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                    ),
                    subtitle: const Text(
                      'Publikasikan bahan pangan berlebih ke katalog peternak',
                      style: TextStyle(fontSize: 12),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: _openCreateFoodSheet,
                  ),
                ],
              ),
            ),
          ],

          // Ringkasan Statistik Admin
          if (user.role == 'admin') ...[
            const SizedBox(height: 14),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Console Ringkasan Administrator',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 12),
                    if (_loadingAdmin)
                      const Center(
                        child: CircularProgressIndicator(
                          color: AppColors.primary,
                        ),
                      )
                    else if (_adminOverview != null)
                      GridView.count(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        crossAxisCount: 2,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                        childAspectRatio: 2.1,
                        children: [
                          _AdminStatTile(
                            label: 'Toko Terdaftar',
                            value: '${_adminOverview!.totalStores}',
                          ),
                          _AdminStatTile(
                            label: 'Total Listing',
                            value:
                                '${_adminOverview!.totalFoods} (${_adminOverview!.availableFoods} aktif)',
                          ),
                          _AdminStatTile(
                            label: 'Total Pesanan',
                            value: '${_adminOverview!.totalOrders}',
                          ),
                          _AdminStatTile(
                            label: 'Total Unit Stok',
                            value: '${_adminOverview!.totalStockKg} unit',
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ],

          const SizedBox(height: 18),
          OutlinedButton.icon(
            onPressed: () async {
              await FoodRescueService.signOut();
              widget.onProfileChanged();
            },
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.danger,
              side: const BorderSide(color: Color(0xFFFECACA)),
              minimumSize: const Size(double.infinity, 46),
            ),
            icon: const Icon(Icons.logout_rounded, size: 18),
            label: const Text('Keluar dari Akun'),
          ),
        ],
      ),
    );
  }
}

class _AdminStatTile extends StatelessWidget {
  final String label;
  final String value;

  const _AdminStatTile({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: AppColors.textMuted,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w900,
              color: AppColors.primaryDark,
            ),
          ),
        ],
      ),
    );
  }
}
