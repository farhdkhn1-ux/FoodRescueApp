import 'package:flutter_test/flutter_test.dart';
import 'package:foodrescue_mobile/main.dart';
import 'package:foodrescue_mobile/utils/formatters.dart';

void main() {
  test('AppFormatters computes Haversine distance accurately', () {
    final dist = AppFormatters.distanceKm(-6.1754, 106.8272, -6.1950, 106.8230);
    expect(dist, isNotNull);
    expect(dist!, greaterThan(2.0));
    expect(dist, lessThan(2.5));
    expect(AppFormatters.formatDistance(0.45), '450 m');
    expect(AppFormatters.formatDistance(1.25), '1.3 km');
  });

  test('AppFormatters formats Rupiah and condition labels cleanly', () {
    expect(AppFormatters.rupiah(15000), contains('15.000'));
    expect(AppFormatters.conditionLabel('fermentasi'), 'Fermentasi');
    expect(AppFormatters.conditionLabel('layak'), 'Segar / Layak');
  });

  testWidgets('FoodRescueApp renders setup guard cleanly when unconfigured',
      (tester) async {
    await tester.pumpWidget(const FoodRescueApp(isConfigured: false));
    expect(find.textContaining('Konfigurasi Supabase'), findsOneWidget);
  });
}
