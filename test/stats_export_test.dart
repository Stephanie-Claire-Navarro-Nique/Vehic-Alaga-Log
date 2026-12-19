import 'package:flutter_test/flutter_test.dart';
import 'package:vehic_alaga_log/logic/stats_calculator.dart';
import 'package:vehic_alaga_log/logic/stats_export.dart';
import 'package:vehic_alaga_log/models/fuel_log.dart';
import 'package:vehic_alaga_log/models/service_record.dart';

StatsResult sample() => StatsCalculator.calculate(
      services: [
        ServiceRecord(
          vehicleId: 'v1',
          serviceName: 'Engine oil, synthetic',
          date: DateTime(2026, 10, 12),
          odometer: 18200,
          cost: 450,
        ),
      ],
      fuel: [
        FuelLog(
          vehicleId: 'v1',
          date: DateTime(2026, 10, 5),
          odometer: 18000,
          liters: 5,
          pricePerLiter: 60,
          totalCost: 300,
        ),
      ],
      range: StatsRange.month,
      now: DateTime(2026, 10, 20),
    );

void main() {
  test('table has summary, month and category rows', () {
    final t = StatsExport.table(sample(), vehicleName: 'Click 150');
    expect(t.rows.first, ['Summary', 'Total cost', '750.00', '']);
    expect(t.rows.any((r) => r[0] == 'Monthly cost' && r[1] == '2026-10'),
        isTrue);
    expect(t.rows.any((r) => r[0] == 'By category' && r[1] == 'Fuel'), isTrue);
  });

  test('csv starts with vehicle and period and quotes commas', () {
    final text = StatsExport.csv(sample(),
        vehicleName: 'Click 150', range: StatsRange.month);
    final lines = text.replaceFirst('\uFEFF', '').split('\n');
    expect(lines[0], 'Vehicle,Click 150');
    expect(lines[1], 'Period,This month');
    expect(text.contains('"Engine oil, synthetic"'), isTrue);
  });

  test('cost per km is blank when distance cannot be worked out', () {
    final r = StatsCalculator.calculate(
      services: const [],
      fuel: [
        FuelLog(
          vehicleId: 'v1',
          date: DateTime(2026, 10, 5),
          odometer: 18000,
          liters: 5,
          pricePerLiter: 60,
          totalCost: 300,
        ),
      ],
      range: StatsRange.month,
      now: DateTime(2026, 10, 20),
    );
    final t = StatsExport.table(r, vehicleName: 'Click 150');
    expect(t.rows.firstWhere((r) => r[1] == 'Cost per km')[2], '');
  });
}
