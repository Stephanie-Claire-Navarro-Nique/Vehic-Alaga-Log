// Plain Dart rules for the odometer of a back-dated or edited service
// (no Flutter code, easy to unit test).
//
// A service on an earlier date must fit between its neighbors by date:
// not lower than an older service, not higher than a newer one, and never
// higher than the vehicle's current odometer.

class OdometerPoint {
  const OdometerPoint(this.date, this.odometer);

  final DateTime date;
  final int odometer;
}

enum ServiceOdometerProblem { none, belowPrevious, aboveNext, aboveCurrent }

class ServiceOdometerCheck {
  const ServiceOdometerCheck(this.problem, [this.limit]);

  final ServiceOdometerProblem problem;

  /// The reading that was broken (for the message). Null when ok.
  final int? limit;

  bool get ok => problem == ServiceOdometerProblem.none;
}

class ServiceOdometerRules {
  /// True when [date] is before today (a service logged late).
  static bool isBackDated(DateTime date, DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    return DateTime(date.year, date.month, date.day).isBefore(today);
  }

  /// Checks [reading] for a service on [date] against the other services
  /// ([others], without the one being edited). Pass [vehicleOdometer] to
  /// also forbid a reading above the vehicle's current odometer.
  static ServiceOdometerCheck check({
    required int reading,
    required DateTime date,
    required List<OdometerPoint> others,
    int? vehicleOdometer,
  }) {
    final day = DateTime(date.year, date.month, date.day);
    int? previous; // highest reading among older services
    int? next; // lowest reading among newer services
    for (final p in others) {
      final d = DateTime(p.date.year, p.date.month, p.date.day);
      if (d.isBefore(day)) {
        if (previous == null || p.odometer > previous) previous = p.odometer;
      } else if (d.isAfter(day)) {
        if (next == null || p.odometer < next) next = p.odometer;
      }
    }
    if (previous != null && reading < previous) {
      return ServiceOdometerCheck(ServiceOdometerProblem.belowPrevious, previous);
    }
    if (next != null && reading > next) {
      return ServiceOdometerCheck(ServiceOdometerProblem.aboveNext, next);
    }
    if (vehicleOdometer != null && reading > vehicleOdometer) {
      return ServiceOdometerCheck(
          ServiceOdometerProblem.aboveCurrent, vehicleOdometer);
    }
    return const ServiceOdometerCheck(ServiceOdometerProblem.none);
  }
}