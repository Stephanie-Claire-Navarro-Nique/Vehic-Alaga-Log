import '../models/fuel_log.dart';
import '../models/service_record.dart';

/// How far back the Stats screen looks. Always whole calendar months.
enum StatsRange { month, threeMonths, year }

/// What was spent in one calendar month.
class MonthCost {
  const MonthCost(this.month, this.fuel, this.service);

  final DateTime month; // always the 1st of the month
  final double fuel;
  final double service;

  double get total => fuel + service;
}

/// What was spent on one kind of thing, for example "Fuel" or "Engine oil".
class CategoryCost {
  const CategoryCost(this.name, this.amount);

  final String name;
  final double amount;
}

class StatsResult {
  const StatsResult({
    required this.total,
    required this.fuelTotal,
    required this.serviceTotal,
    required this.kmDriven,
    required this.months,
    required this.categories,
  });

  final double total;
  final double fuelTotal;
  final double serviceTotal;

  /// Distance between the lowest and highest odometer reading in the period,
  /// or null when there are fewer than two readings.
  final int? kmDriven;
  final List<MonthCost> months;
  final List<CategoryCost> categories; // biggest first

  /// Total cost divided by the distance, or null when it cannot be worked out.
  double? get perKm {
    final km = kmDriven;
    if (km == null || km <= 0) return null;
    return total / km;
  }

  bool get hasCosts => total > 0;
}

/// Plain Dart rules for the Stats screen (no Flutter code, easy to unit test).
class StatsCalculator {
  /// How many months before the current one the range reaches back.
  static int monthsBack(StatsRange range) {
    switch (range) {
      case StatsRange.month:
        return 0;
      case StatsRange.threeMonths:
        return 2;
      case StatsRange.year:
        return 11;
    }
  }

  /// The most categories shown. The rest are added up as "Other".
  static const int maxCategories = 6;

  static StatsResult calculate({
    required List<ServiceRecord> services,
    required List<FuelLog> fuel,
    required StatsRange range,
    required DateTime now,
    DateTime? odometerResetAt,
  }) {
    final back = monthsBack(range);
    final start = DateTime(now.year, now.month - back, 1);
    final end = DateTime(now.year, now.month + 1, 1); // exclusive

    bool inRange(DateTime d) => !d.isBefore(start) && d.isBefore(end);

    final fuelIn = fuel.where((f) => inRange(f.date)).toList();
    final servicesIn = services.where((s) => inRange(s.date)).toList();

    final fuelTotal = fuelIn.fold<double>(0, (sum, f) => sum + f.totalCost);
    final serviceTotal =
        servicesIn.fold<double>(0, (sum, s) => sum + s.cost);

    // One entry per calendar month, oldest first.
    final months = <MonthCost>[];
    for (var i = 0; i <= back; i++) {
      final m = DateTime(start.year, start.month + i, 1);
      var f = 0.0;
      var s = 0.0;
      for (final log in fuelIn) {
        if (log.date.year == m.year && log.date.month == m.month) {
          f += log.totalCost;
        }
      }
      for (final record in servicesIn) {
        if (record.date.year == m.year && record.date.month == m.month) {
          s += record.cost;
        }
      }
      months.add(MonthCost(m, f, s));
    }

    // Categories: fuel, and each kind of service on its own.
    final amounts = <String, double>{};
    final names = <String, String>{};
    for (final record in servicesIn) {
      if (record.cost <= 0) continue;
      final name = record.serviceName.trim().isEmpty
          ? 'Other services'
          : record.serviceName.trim();
      final key = name.toLowerCase();
      names.putIfAbsent(key, () => name);
      amounts[key] = (amounts[key] ?? 0) + record.cost;
    }
    final categories = <CategoryCost>[
      if (fuelTotal > 0) CategoryCost('Fuel', fuelTotal),
      for (final entry in amounts.entries)
        CategoryCost(names[entry.key]!, entry.value),
    ]..sort((a, b) => b.amount.compareTo(a.amount));

    var shown = categories;
    if (categories.length > maxCategories) {
      final rest = categories
          .sublist(maxCategories - 1)
          .fold<double>(0, (sum, c) => sum + c.amount);
      shown = [...categories.sublist(0, maxCategories - 1), CategoryCost('Other', rest)];
    }

    // Distance driven: highest minus lowest odometer reading in the period.
    // Readings from before an odometer reset belong to the old odometer.
    final resetDay = odometerResetAt == null
        ? null
        : DateTime(
            odometerResetAt.year, odometerResetAt.month, odometerResetAt.day);
    bool onNewOdometer(DateTime d) =>
        resetDay == null ||
        !DateTime(d.year, d.month, d.day).isBefore(resetDay);

    final readings = <int>[
      for (final f in fuelIn)
        if (f.odometer > 0 && onNewOdometer(f.date)) f.odometer,
      for (final s in servicesIn)
        if (s.odometer != null && s.odometer! > 0 && onNewOdometer(s.date))
          s.odometer!,
    ];
    int? km;
    if (readings.length >= 2) {
      readings.sort();
      final diff = readings.last - readings.first;
      if (diff > 0) km = diff;
    }

    return StatsResult(
      total: fuelTotal + serviceTotal,
      fuelTotal: fuelTotal,
      serviceTotal: serviceTotal,
      kmDriven: km,
      months: months,
      categories: shown,
    );
  }
}
