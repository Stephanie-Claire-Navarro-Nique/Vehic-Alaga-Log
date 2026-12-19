import 'package:flutter_test/flutter_test.dart';
import 'package:vehic_alaga_log/logic/service_odometer_rules.dart';

void main() {
  final others = [
    OdometerPoint(DateTime(2026, 10, 12), 17900),
    OdometerPoint(DateTime(2026, 11, 27), 19900),
  ];
  final oct15 = DateTime(2026, 10, 15);

  test('reading between its neighbors is ok', () {
    final r = ServiceOdometerRules.check(
        reading: 18200, date: oct15, others: others, vehicleOdometer: 20800);
    expect(r.ok, true);
  });

  test('30,000 on Oct 15 is above the newer service', () {
    final r = ServiceOdometerRules.check(
        reading: 30000, date: oct15, others: others, vehicleOdometer: 20800);
    expect(r.problem, ServiceOdometerProblem.aboveNext);
    expect(r.limit, 19900);
  });

  test('reading below an older service is rejected', () {
    final r = ServiceOdometerRules.check(
        reading: 17000, date: oct15, others: others);
    expect(r.problem, ServiceOdometerProblem.belowPrevious);
    expect(r.limit, 17900);
  });

  test('reading above the current odometer is rejected', () {
    final r = ServiceOdometerRules.check(
        reading: 21000,
        date: DateTime(2026, 12, 1),
        others: others,
        vehicleOdometer: 20800);
    expect(r.problem, ServiceOdometerProblem.aboveCurrent);
    expect(r.limit, 20800);
  });

  test('first service has no neighbors', () {
    final r = ServiceOdometerRules.check(
        reading: 5000, date: oct15, others: const [], vehicleOdometer: 20800);
    expect(r.ok, true);
  });

  test('isBackDated is true only before today', () {
    final now = DateTime(2026, 12, 14, 15, 30);
    expect(ServiceOdometerRules.isBackDated(DateTime(2026, 12, 13), now), true);
    expect(ServiceOdometerRules.isBackDated(DateTime(2026, 12, 14), now), false);
  });
}
