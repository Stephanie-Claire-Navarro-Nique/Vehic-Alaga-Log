import 'package:flutter_test/flutter_test.dart';
import 'package:vehic_alaga_log/logic/fuel_calculator.dart';
import 'package:vehic_alaga_log/models/fuel_log.dart';

FuelLog _log(String id, int odometer, double liters, {bool full = true}) {
  return FuelLog(
    id: id,
    vehicleId: 'v1',
    date: DateTime(2026, 1, 1).add(Duration(days: odometer ~/ 100)),
    odometer: odometer,
    liters: liters,
    pricePerLiter: 60,
    totalCost: liters * 60,
    fullTank: full,
  );
}

void main() {
  group('FuelCalculator', () {
    test('one full tank gives no km/L yet', () {
      final result = FuelCalculator.kmPerLitre([_log('a', 1000, 8)]);
      expect(result, isEmpty);
      expect(FuelCalculator.stats([_log('a', 1000, 8)]).last, isNull);
    });

    test('two full tanks give km/L for the second one', () {
      final result =
          FuelCalculator.kmPerLitre([_log('a', 1000, 8), _log('b', 1300, 6)]);
      expect(result['b'], closeTo(50.0, 0.001));
      expect(result.containsKey('a'), isFalse);
    });

    test('partial fills in between are added to the liters', () {
      final logs = [
        _log('a', 1000, 8),
        _log('b', 1300, 6),
        _log('c', 1500, 4, full: false),
        _log('d', 1600, 5),
      ];
      final result = FuelCalculator.kmPerLitre(logs);
      expect(result['d'], closeTo(300 / 9, 0.001));
      expect(result.containsKey('c'), isFalse);

      final stats = FuelCalculator.stats(logs);
      expect(stats.last, closeTo(300 / 9, 0.001));
      expect(stats.previous, closeTo(50.0, 0.001));
      expect(stats.average, closeTo(40.0, 0.001));
      expect(stats.improving, isFalse);
    });

    test('the order of the list does not matter', () {
      final result =
          FuelCalculator.kmPerLitre([_log('b', 1300, 6), _log('a', 1000, 8)]);
      expect(result['b'], closeTo(50.0, 0.001));
    });
  });
}
