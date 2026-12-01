import 'package:flutter_test/flutter_test.dart';
import 'package:vehic_alaga_log/logic/service_filter.dart';
import 'package:vehic_alaga_log/models/service_record.dart';

ServiceRecord _s(String name, DateTime date) => ServiceRecord(
      vehicleId: 'v1',
      serviceName: name,
      date: date,
      cost: 100,
    );

void main() {
  final records = [
    _s('Engine oil', DateTime(2026, 10, 12)),
    _s('Chain clean and lube', DateTime(2026, 9, 28)),
    _s('Engine oil', DateTime(2026, 4, 2)),
    _s('Air filter', DateTime(2026, 6, 15)),
  ];

  test('no filter keeps everything', () {
    const filter = ServiceFilter();
    expect(filter.isActive, isFalse);
    expect(filter.apply(records), hasLength(4));
  });

  test('filters by name, ignoring upper and lower case', () {
    const filter = ServiceFilter(serviceName: 'engine OIL');
    expect(filter.isActive, isTrue);
    expect(filter.apply(records), hasLength(2));
  });

  test('the date range includes both end days', () {
    final filter =
        ServiceFilter(from: DateTime(2026, 9, 28), to: DateTime(2026, 10, 12));
    final result = filter.apply(records);
    expect(result, hasLength(2));
  });

  test('name and dates work together', () {
    final filter = ServiceFilter(
        serviceName: 'Engine oil', from: DateTime(2026, 6, 1));
    final result = filter.apply(records);
    expect(result, hasLength(1));
    expect(result.single.date, DateTime(2026, 10, 12));
  });

  test('topNames lists the most used names first', () {
    final names = ServiceFilter.topNames(records);
    expect(names.first, 'Engine oil');
    expect(names, hasLength(3));
  });

  test('topNames respects the maximum', () {
    expect(ServiceFilter.topNames(records, max: 2), hasLength(2));
  });
}
