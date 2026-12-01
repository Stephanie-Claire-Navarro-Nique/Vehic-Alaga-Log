import 'package:flutter_test/flutter_test.dart';
import 'package:vehic_alaga_log/logic/due_calculator.dart';
import 'package:vehic_alaga_log/logic/fuel_calculator.dart';
import 'package:vehic_alaga_log/logic/stats_calculator.dart';
import 'package:vehic_alaga_log/models/fuel_log.dart';
import 'package:vehic_alaga_log/models/reminder_rule.dart';
import 'package:vehic_alaga_log/models/service_record.dart';

ServiceRecord _service(DateTime date, int km) => ServiceRecord(
      vehicleId: 'v1',
      serviceName: 'Engine oil',
      date: date,
      odometer: km,
      cost: 450,
    );

FuelLog _fuel(String id, DateTime date, int km, double liters) => FuelLog(
      id: id,
      vehicleId: 'v1',
      date: date,
      odometer: km,
      liters: liters,
      pricePerLiter: 60,
      totalCost: liters * 60,
    );

void main() {
  final today = DateTime(2026, 12, 1);
  final resetDay = DateTime(2026, 6, 1);

  group('due status after an odometer reset', () {
    const kmOnly =
        ReminderRule(vehicleId: 'v1', serviceName: 'Engine oil', intervalKm: 3000);
    const kmAndTime = ReminderRule(
        vehicleId: 'v1',
        serviceName: 'Engine oil',
        intervalKm: 3000,
        intervalMonths: 12);

    test('without a reset the distance is used', () {
      final info = calculateDue(
        rule: kmOnly,
        last: _service(DateTime(2026, 1, 10), 18200),
        currentOdometer: 100,
        today: today,
      );
      expect(info.dueKm, 21200);
    });

    test('a service from before the reset ignores distance', () {
      final info = calculateDue(
        rule: kmOnly,
        last: _service(DateTime(2026, 1, 10), 18200),
        currentOdometer: 100,
        today: today,
        odometerResetAt: resetDay,
      );
      expect(info.dueKm, isNull);
      expect(info.status, DueStatus.unknown);
    });

    test('a service from before the reset still counts by date', () {
      final info = calculateDue(
        rule: kmAndTime,
        last: _service(DateTime(2026, 1, 10), 18200),
        currentOdometer: 100,
        today: today,
        odometerResetAt: resetDay,
      );
      expect(info.dueKm, isNull);
      expect(info.dueDate, DateTime(2027, 1, 10));
      expect(info.status, DueStatus.ok);
    });

    test('a service after the reset uses distance again', () {
      final info = calculateDue(
        rule: kmOnly,
        last: _service(DateTime(2026, 7, 1), 50),
        currentOdometer: 100,
        today: today,
        odometerResetAt: resetDay,
      );
      expect(info.dueKm, 3050);
    });

    test('a service on the reset day counts as after the reset', () {
      final info = calculateDue(
        rule: kmOnly,
        last: _service(resetDay, 10),
        currentOdometer: 100,
        today: today,
        odometerResetAt: resetDay,
      );
      expect(info.dueKm, 3010);
    });
  });

  group('km/L and stats after an odometer reset', () {
    final logs = [
      _fuel('a', DateTime(2026, 1, 1), 60000, 8),
      _fuel('b', DateTime(2026, 2, 1), 60300, 6),
      _fuel('c', DateTime(2026, 7, 1), 100, 8),
      _fuel('d', DateTime(2026, 8, 1), 400, 6),
    ];

    test('km/L ignores fill-ups from before the reset', () {
      final result = FuelCalculator.kmPerLitre(logs, since: resetDay);
      expect(result.keys, ['d']);
      expect(result['d'], closeTo(50.0, 0.001));
    });

    test('without a reset the old readings are still used', () {
      final result = FuelCalculator.kmPerLitre(logs);
      expect(result.containsKey('b'), isTrue);
    });

    test('distance driven ignores readings from before the reset', () {
      final result = StatsCalculator.calculate(
        services: const [],
        fuel: logs,
        range: StatsRange.year,
        now: DateTime(2026, 12, 1),
        odometerResetAt: resetDay,
      );
      expect(result.kmDriven, 300);
    });
  });
}
