import 'package:flutter_test/flutter_test.dart';
import 'package:sevalink_app/core/utils/distance_helper.dart';
import 'package:sevalink_app/core/utils/seva_currency.dart';
import 'package:sevalink_app/shared/widgets/seva_trade_catalog.dart';

void main() {
  group('DistanceHelper', () {
    test('returns null when any coordinate is null or 0.0', () {
      expect(DistanceHelper.formatDistanceKm(null, 79.8744, 6.9096, 79.8527), isNull);
      expect(DistanceHelper.formatDistanceKm(6.8902, null, 6.9096, 79.8527), isNull);
      expect(DistanceHelper.formatDistanceKm(6.8902, 79.8744, null, 79.8527), isNull);
      expect(DistanceHelper.formatDistanceKm(6.8902, 79.8744, 6.9096, null), isNull);
      expect(DistanceHelper.formatDistanceKm(0.0, 0.0, 6.9096, 79.8527), isNull);
      expect(DistanceHelper.formatDistanceKm(6.8902, 79.8744, 0.0, 0.0), isNull);
      expect(DistanceHelper.formatDistanceKm(0.0, 79.8744, 6.9096, 79.8527), isNull);
      expect(DistanceHelper.formatDistanceKm(6.8902, 79.8744, 6.9096, 0.0), isNull);
    });

    test('formats Colombo 05 distances cleanly', () {
      // Colombo 05 (Havelock / Kirulapone) -> Colombo 03 (Kollupitiya)
      final shortTrip = DistanceHelper.formatDistanceKm(
        6.8902,
        79.8744,
        6.9096,
        79.8527,
      );
      expect(shortTrip, isNotNull);
      expect(shortTrip, matches(RegExp(r'^\d+\.\d km$')));
      final shortKm = DistanceHelper.distanceKm(6.8902, 79.8744, 6.9096, 79.8527)!;
      expect(shortKm, inInclusiveRange(2.8, 3.6));

      // Same point
      expect(
        DistanceHelper.formatDistanceKm(6.8902, 79.8744, 6.8902, 79.8744),
        '< 0.1 km',
      );

      // Long trip: Colombo 05 -> Kandy
      final longTrip = DistanceHelper.formatDistanceKm(
        6.8902,
        79.8744,
        7.2906,
        80.6337,
      );
      expect(longTrip, isNotNull);
      expect(longTrip, matches(RegExp(r'^\d+ km$')));
    });
  });

  group('SevaCurrency', () {
    test('formats LKR amounts as Rs. with comma separators', () {
      expect(SevaCurrency.formatLkr(4500), 'Rs. 4,500');
      expect(SevaCurrency.formatLkr(4500.0), 'Rs. 4,500');
      expect(SevaCurrency.formatLkr(0), 'Rs. 0');
      expect(SevaCurrency.formatLkr(450), 'Rs. 450');
      expect(SevaCurrency.formatLkr(1250000), 'Rs. 1,250,000');
      expect(SevaCurrency.formatLkr(-4500), '-Rs. 4,500');
    });

    test('formats rate units with full words and never /hr', () {
      expect(SevaCurrency.formatRateUnit('HOURLY'), 'per hour');
      expect(SevaCurrency.formatRateUnit('hourly'), 'per hour');
      expect(SevaCurrency.formatRateUnit('PER_HOUR'), 'per hour');
      expect(SevaCurrency.formatRateUnit('FIXED'), 'per task');
      expect(SevaCurrency.formatRateUnit('TASK'), 'per task');
      expect(SevaCurrency.formatRateUnit(null), 'per task');
      expect(SevaCurrency.formatRateUnit(''), 'per task');
      expect(SevaCurrency.formatRate(4500, 'HOURLY'), 'Rs. 4,500 per hour');
      expect(SevaCurrency.formatRate(4500, 'FIXED'), 'Rs. 4,500 per task');
    });
  });

  group('SevaTradeCatalog', () {
    test('contains 8 trades and resolves SVG assets and backend category IDs', () {
      expect(SevaTradeCatalog.all.length, 8);
      expect(
        SevaTradeCatalog.svgFor('Electrical'),
        'assets/icons/trades/electrician.svg',
      );
      expect(
        SevaTradeCatalog.svgFor('Deep Cleaning'),
        'assets/icons/trades/cleaner.svg',
      );

      final serverCategories = [
        {'id': 1, 'name': 'Electrical & Wiring'},
        {'id': 2, 'name': 'Plumbing'},
        {'id': 5, 'name': 'Home Cleaning'},
      ];

      expect(
        SevaTradeCatalog.resolveBackendCategoryId('Electrician', serverCategories),
        1,
      );
      expect(
        SevaTradeCatalog.resolveBackendCategoryId('Plumber', serverCategories),
        2,
      );
      expect(
        SevaTradeCatalog.resolveBackendCategoryId('Cleaner', serverCategories),
        5,
      );
      expect(
        SevaTradeCatalog.resolveBackendCategoryId('Gardener', serverCategories),
        isNull,
      );
    });
  });
}
