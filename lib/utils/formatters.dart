import 'dart:math' as math;
import 'package:intl/intl.dart';

class AppFormatters {
  static final _rupiah = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  static String rupiah(num value) => _rupiah.format(value);

  static String shortDateWib(String? iso) {
    if (iso == null || iso.isEmpty) return '-';
    final parsed = DateTime.tryParse(iso);
    if (parsed == null) return '-';
    final wib = parsed.toUtc().add(const Duration(hours: 7));
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
    ];
    final hh = wib.hour.toString().padLeft(2, '0');
    final mm = wib.minute.toString().padLeft(2, '0');
    return '${wib.day} ${months[wib.month - 1]} ${wib.year}, $hh.$mm WIB';
  }

  /// Menghitung jarak Haversine dalam kilometer antara 2 titik koordinat GPS.
  static double? distanceKm(
    double? lat1,
    double? lon1,
    double? lat2,
    double? lon2,
  ) {
    if (lat1 == null || lon1 == null || lat2 == null || lon2 == null) {
      return null;
    }
    const earthRadiusKm = 6371.0;
    final dLat = _degToRad(lat2 - lat1);
    final dLon = _degToRad(lon2 - lon1);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_degToRad(lat1)) *
            math.cos(_degToRad(lat2)) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadiusKm * c;
  }

  static double _degToRad(double deg) => deg * (math.pi / 180.0);

  static String formatDistance(double? km) {
    if (km == null) return 'Jarak tidak diketahui';
    if (km < 1) {
      return '${(km * 1000).round()} m';
    }
    return '${km.toStringAsFixed(1)} km';
  }

  static String conditionLabel(String? condition) {
    switch (condition) {
      case 'layak':
      case 'segar':
        return 'Segar / Layak';
      case 'fermentasi':
        return 'Fermentasi';
      case 'kering':
        return 'Bahan Kering';
      case 'basah':
        return 'Basah / Bubur';
      case 'afkir':
        return 'Afkir / Olahan';
      default:
        return condition ?? 'Layak Pakan';
    }
  }

  static String pickupLabel(String? method) {
    switch (method) {
      case 'pickup':
        return 'Ambil di Toko (Pickup)';
      case 'delivery':
        return 'Antar Kurir (Delivery)';
      case 'both':
        return 'Pickup & Delivery';
      default:
        return 'Pickup';
    }
  }
}
