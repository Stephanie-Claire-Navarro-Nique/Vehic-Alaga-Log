import '../models/fuel_log.dart';

/// Summary numbers of a vehicle's fuel history.
class FuelStats {
  const FuelStats({this.last, this.previous, this.average});

  final double? last; // km/L of the latest full tank
  final double? previous; // km/L of the full tank before it
  final double? average; // total km divided by total liters

  /// True when the latest km/L is at least as good as the one before.
  bool? get improving =>
      (last == null || previous == null) ? null : last! >= previous!;
}

class _Segment {
  const _Segment(this.log, this.km, this.liters);
  final FuelLog log;
  final int km;
  final double liters;
  double get kmPerLitre => km / liters;
}

/// Plain Dart rules for km/L (no Flutter code, easy to unit test).
///
/// Full-tank method: the km driven between two full tanks, divided by the
/// liters put in after the first one (partial fills in between are added).
class FuelCalculator {
  /// Fill-ups before [since] (an odometer reset) are left out, because their
  /// odometer numbers belong to the old odometer.
  static List<FuelLog> _since(List<FuelLog> logs, DateTime? since) {
    if (since == null) return logs;
    final day = DateTime(since.year, since.month, since.day);
    return logs
        .where((l) =>
            !DateTime(l.date.year, l.date.month, l.date.day).isBefore(day))
        .toList();
  }

  static List<_Segment> _segments(List<FuelLog> allLogs, [DateTime? since]) {
    final logs = _since(allLogs, since);
    final sorted = [...logs]..sort((a, b) {
        final byOdometer = a.odometer.compareTo(b.odometer);
        return byOdometer != 0 ? byOdometer : a.date.compareTo(b.date);
      });

    final segments = <_Segment>[];
    int? previousFullOdometer;
    var litersSince = 0.0;

    for (final log in sorted) {
      litersSince += log.liters;
      if (!log.fullTank) continue;

      final start = previousFullOdometer;
      if (start != null && log.odometer > start && litersSince > 0) {
        segments.add(_Segment(log, log.odometer - start, litersSince));
      }
      previousFullOdometer = log.odometer;
      litersSince = 0;
    }
    return segments;
  }

  /// km/L for every full tank that has an earlier full tank to compare with.
  static Map<String, double> kmPerLitre(List<FuelLog> logs,
      {DateTime? since}) {
    final result = <String, double>{};
    for (final s in _segments(logs, since)) {
      final id = s.log.id;
      if (id != null) result[id] = s.kmPerLitre;
    }
    return result;
  }

  static FuelStats stats(List<FuelLog> logs, {DateTime? since}) {
    final segments = _segments(logs, since);
    if (segments.isEmpty) return const FuelStats();

    var km = 0;
    var liters = 0.0;
    for (final s in segments) {
      km += s.km;
      liters += s.liters;
    }
    return FuelStats(
      last: segments.last.kmPerLitre,
      previous:
          segments.length >= 2 ? segments[segments.length - 2].kmPerLitre : null,
      average: liters > 0 ? km / liters : null,
    );
  }
}
