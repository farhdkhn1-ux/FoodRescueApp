import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/food_rescue_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

class PaymentSheet extends StatefulWidget {
  final int orderId;
  final double totalAmount;
  final String itemName;
  final void Function(String reference, String method)? onPaid;

  const PaymentSheet({
    super.key,
    required this.orderId,
    required this.totalAmount,
    required this.itemName,
    this.onPaid,
  });

  @override
  State<PaymentSheet> createState() => _PaymentSheetState();
}

class _PaymentSheetState extends State<PaymentSheet> {
  String _selectedMethod = 'qris';
  int _step = 0; // 0: pilih metode, 1: kode bayar, 2: sukses
  bool _loading = false;
  late final String _reference;

  static const _methods = [
    (
      id: 'qris',
      title: 'QRIS Instan',
      subtitle: 'GoPay, OVO, DANA, ShopeePay, Mobile Banking',
      badge: 'Tercepat',
    ),
    (
      id: 'va_bca',
      title: 'BCA Virtual Account',
      subtitle: 'Transfer otomatis via m-BCA / myBCA',
      badge: 'VA',
    ),
    (
      id: 'va_bni',
      title: 'BNI Virtual Account',
      subtitle: 'Transfer otomatis via BNI Mobile Banking',
      badge: 'VA',
    ),
    (
      id: 'va_bri',
      title: 'BRI Virtual Account (BRIVA)',
      subtitle: 'Transfer otomatis via BRImo / ATM BRI',
      badge: 'VA',
    ),
    (
      id: 'cod',
      title: 'Bayar di Tempat (COD / Pickup)',
      subtitle: 'Bayar langsung saat penjemputan bahan pakan',
      badge: 'Tunai',
    ),
  ];

  @override
  void initState() {
    super.initState();
    final suffix = DateTime.now().millisecondsSinceEpoch.toString().substring(7);
    _reference = 'FR-ORD-${widget.orderId}-$suffix';
  }

  String get _vaNumber {
    final prefix = switch (_selectedMethod) {
      'va_bca' => '70001',
      'va_bni' => '8808',
      'va_bri' => '26215',
      _ => '88001',
    };
    return '${prefix}0812${widget.orderId.toString().padLeft(6, '0')}';
  }

  Future<void> _confirmPayment() async {
    setState(() => _loading = true);
    final status = _selectedMethod == 'cod' ? 'pending' : 'paid';
    final ok = await FoodRescueService.recordOrderPayment(
      orderId: widget.orderId,
      paymentStatus: status,
      paymentMethod: _selectedMethod,
      paymentReference: _reference,
    );
    if (!mounted) return;
    if (!ok) {
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.danger,
          content: Text(
            'Gagal menyimpan status pembayaran ke server. Pastikan koneksi stabil dan migrasi W7 sudah aktif.',
          ),
        ),
      );
      return;
    }
    setState(() {
      _loading = false;
      _step = 2;
    });
    widget.onPaid?.call(_reference, _selectedMethod);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(
        20,
        16,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'PAYMENT GATEWAY FOOD RESCUE',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primary,
                          letterSpacing: 0.7,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Pesanan #${widget.orderId}',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        widget.itemName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.primaryBorder),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Total Tagihan',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primaryDark,
                    ),
                  ),
                  Text(
                    AppFormatters.rupiah(widget.totalAmount),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            if (_step == 0) ...[
              const Text(
                'Pilih Metode Pembayaran',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              ..._methods.map((m) {
                final selected = _selectedMethod == m.id;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: InkWell(
                    onTap: () => setState(() => _selectedMethod = m.id),
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: selected ? AppColors.primarySoft : Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: selected ? AppColors.primary : AppColors.border,
                          width: selected ? 1.6 : 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            selected
                                ? Icons.radio_button_checked_rounded
                                : Icons.radio_button_off_rounded,
                            color: selected
                                ? AppColors.primary
                                : AppColors.textMuted,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  m.title,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  m.subtitle,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.background,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              m.badge,
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
              const SizedBox(height: 8),
              ElevatedButton(
                onPressed: () => setState(() => _step = 1),
                child: const Text('Lanjut ke Pembayaran'),
              ),
            ] else if (_step == 1) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  children: [
                    Text(
                      'Kode Referensi: $_reference',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primaryDark,
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (_selectedMethod == 'qris') ...[
                      Container(
                        width: 150,
                        height: 150,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.primary, width: 2),
                        ),
                        child: const Icon(
                          Icons.qr_code_2_rounded,
                          size: 126,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'Scan QRIS di atas via e-wallet / m-banking (Mode Sandbox)',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ] else if (_selectedMethod.startsWith('va_')) ...[
                      const Text(
                        'Nomor Virtual Account',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 4),
                      SelectableText(
                        _vaNumber,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: _vaNumber));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Nomor Virtual Account disalin!'),
                            ),
                          );
                        },
                        icon: const Icon(Icons.copy_rounded, size: 15),
                        label: const Text('Salin Nomor VA'),
                      ),
                    ] else ...[
                      const Icon(
                        Icons.payments_rounded,
                        size: 42,
                        color: AppColors.accentAmber,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Siapkan uang pas ${AppFormatters.rupiah(widget.totalAmount)} saat mengambil bahan pakan di lokasi toko.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  OutlinedButton(
                    onPressed: _loading ? null : () => setState(() => _step = 0),
                    child: const Text('Ganti'),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _loading ? null : _confirmPayment,
                      child: _loading
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(
                              _selectedMethod == 'cod'
                                  ? 'Konfirmasi COD'
                                  : 'Simulasikan Bayar Lunas',
                            ),
                    ),
                  ),
                ],
              ),
            ] else ...[
              Center(
                child: Column(
                  children: [
                    Container(
                      width: 60,
                      height: 60,
                      decoration: const BoxDecoration(
                        color: AppColors.primary,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.check_rounded,
                        color: Colors.white,
                        size: 34,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _selectedMethod == 'cod'
                          ? 'Metode COD Dikonfirmasi!'
                          : 'Pembayaran Lunas Diverifikasi!',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Ref: $_reference',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Selesai'),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
