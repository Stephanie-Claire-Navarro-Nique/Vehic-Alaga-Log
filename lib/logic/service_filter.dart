// Plain Dart (no Flutter code): the filter of the Services list.

import '../models/service_record.dart';

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Filters services by name and by a date range. Empty means "any".
class ServiceFilter {
  const ServiceFilter({this.serviceName, this.from, this.to});

  final String? serviceName;
  final DateTime? from;
  final DateTime? to;

  bool get isActive => serviceName != null || from != null || to != null;

  bool matches(ServiceRecord record) {
    final name = serviceName;
    if (name != null &&
        record.serviceName.trim().toLowerCase() != name.trim().toLowerCase()) {
      return false;
    }
    final day = _dateOnly(record.date);
    if (from != null && day.isBefore(_dateOnly(from!))) return false;
    if (to != null && day.isAfter(_dateOnly(to!))) return false;
    return true;
  }

  List<ServiceRecord> apply(List<ServiceRecord> records) =>
      isActive ? records.where(matches).toList() : records;

  /// The service names used most often, for the filter chips.
  static List<String> topNames(List<ServiceRecord> records, {int max = 8}) {
    final counts = <String, int>{};
    final shown = <String, String>{};
    for (final r in records) {
      final name = r.serviceName.trim();
      if (name.isEmpty) continue;
      final key = name.toLowerCase();
      shown.putIfAbsent(key, () => name);
      counts[key] = (counts[key] ?? 0) + 1;
    }
    final keys = counts.keys.toList()
      ..sort((a, b) {
        final byCount = counts[b]!.compareTo(counts[a]!);
        return byCount != 0 ? byCount : a.compareTo(b);
      });
    return [for (final k in keys.take(max)) shown[k]!];
  }
}
