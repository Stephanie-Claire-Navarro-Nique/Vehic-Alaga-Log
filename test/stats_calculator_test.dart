import 'package:flutter_test/flutter_test.dart';
import 'package:vehic_alaga_log/logic/stats_calculator.dart';
import 'package:vehic_alaga_log/models/fuel_log.dart';
import 'package:vehic_alaga_log/models/service_record.dart';

FuelLog fuel(DateTime date, int odometer, double cost) => FuelLog(
      vehicleId: 'v1',
      date: date,
      odometer: odometer,
      liters: 5,
      pricePerLiter: cost / 5,
      totalCost: cost,
    );

ServiceRecord service(DateTime date, String name, double cost, {int? km}) =>
    ServiceRecord(
      vehicleId: 'v1',
      serviceName: name,
      date: date,
      odometer: km,
      cost: cost,
    );

void main() {
  final now = DateTime(2026, 10, 20);

  test('adds fuel and services inside the period only', () {
    final result = StatsCalculator.calculate(
      services: [
        service(DateTime(2026, 10, 12), 'Engine oil', 450),
        service(DateTime(2026, 5, 1), 'Tires', 3000), // too old
      ],
      fuel: [
        fuel(DateTime(2026, 10, 5), 18000, 300),
        fuel(DateTime(2026, 9, 5), 17500, 280),
      ],
      range: StatsRange.threeMonths,
      now: now,
    );
    expect(result.fuelTotal, 580);
    expect(result.serviceTotal, 450);
    expect(result.total, 1030);
  });

  test('the Month range only counts the current month', () {
    final result = StatsCalculator.calculate(
      services: const [],
      fuel: [
        fuel(DateTime(2026, 10, 5), 18000, 300),
        fuel(DateTime(2026, 9, 28), 17500, 280),
      ],
      range: StatsRange.month,
      now: now,
    );
    expect(result.total, 300);
    expect(result.months.length, 1);
  });

  test('there is one entry for every month, oldest first', () {
    final result = StatsCalculator.calculate(
      services: const [],
      fuel: const [],
      range: StatsRange.year,
      now: now,
    );
    expect(result.months.length, 12);
    expect(result.months.first.month, DateTime(2025, 11, 1));
    expect(result.months.last.month, DateTime(2026, 10, 1));
  });

  test('cost per km uses the spread of odometer readings', () {
    final result = StatsCalculator.calculate(
      services: [service(DateTime(2026, 10, 12), 'Oil', 500, km: 18200)],
      fuel: [
        fuel(DateTime(2026, 10, 1), 18000, 250),
        fuel(DateTime(2026, 10, 15), 18500, 250),
      ],
      range: StatsRange.month,
      now: now,
    );
    expect(result.kmDriven, 500);
    expect(result.perKm, 2.0); // 1000 / 500
  });

  test('cost per km is unknown with fewer than two readings', () {
    final result = StatsCalculator.calculate(
      services: const [],
      fuel: [fuel(DateTime(2026, 10, 1), 18000, 250)],
      range: StatsRange.month,
      now: now,
    );
    expect(result.kmDriven, isNull);
    expect(result.perKm, isNull);
  });

  test('categories are biggest first and same names are added up', () {
    final result = StatsCalculator.calculate(
      services: [
        service(DateTime(2026, 10, 2), 'Engine oil', 400),
        service(DateTime(2026, 10, 9), 'engine oil ', 350),
        service(DateTime(2026, 10, 10), 'Chain lube', 100),
        service(DateTime(2026, 10, 11), 'Free check', 0), // no cost, skipped
      ],
      fuel: [fuel(DateTime(2026, 10, 5), 18000, 500)],
      range: StatsRange.month,
      now: now,
    );
    expect(result.categories.map((c) => c.name), ['Engine oil', 'Fuel', 'Chain lube']);
    expect(result.categories.first.amount, 750);
  });

  test('more than six categories are folded into Other', () {
    final result = StatsCalculator.calculate(
      services: [
        for (var i = 0; i < 8; i++)
          service(DateTime(2026, 10, 1 + i), 'Job $i', 100.0 + i),
      ],
      fuel: const [],
      range: StatsRange.month,
      now: now,
    );
    expect(result.categories.length, StatsCalculator.maxCategories);
    expect(result.categories.last.name, 'Other');
  });
}
