import 'dart:math' as math;

import '../models/reminder_rule.dart';
import '../models/service_record.dart';

enum DueStatus { ok, soon, overdue, unknown }

class DueInfo {
  const DueInfo({
    this.dueKm,
    this.dueDate,
    this.kmLeft,
    this.daysLeft,
    this.progress = 0,
    required this.status,
  });

  final int? dueKm;
  final DateTime? dueDate;
  final int? kmLeft;
  final int? daysLeft;
  final double progress; // 0 to 1, how much of the interval is used
  final DueStatus status;
}

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Jan 31 plus 1 month is Feb 28 (or 29), never March 3.
DateTime addMonths(DateTime d, int months) {
  final total = d.month - 1 + months;
  final year = d.year + total ~/ 12;
  final month = total % 12 + 1;
  final lastDay = DateTime(year, month + 1, 0).day;
  return DateTime(year, month, d.day > lastDay ? lastDay : d.day);
}

/// Plain Dart (no Flutter code): works out the next due point and status.
DueInfo calculateDue({
  required ReminderRule rule,
  required ServiceRecord? last,
  required int currentOdometer,
  required DateTime today,
  bool useDistance = true,
  int soonKm = 500,
  int soonDays = 14,
  DateTime? odometerResetAt,
}) {
  if (last == null) return const DueInfo(status: DueStatus.unknown);

  // A service done before the odometer was replaced was measured on the old
  // odometer, so its distance cannot be compared. Only its date still counts.
  final measuredOnOldOdometer = odometerResetAt != null &&
      _dateOnly(last.date).isBefore(_dateOnly(odometerResetAt));
  final intervalKm =
      (useDistance && !measuredOnOldOdometer) ? rule.intervalKm : null;
  final dueKm = (intervalKm != null && last.odometer != null)
      ? last.odometer! + intervalKm
      : null;
  final dueDate = rule.intervalMonths != null
      ? addMonths(last.date, rule.intervalMonths!)
      : null;

  if (dueKm == null && dueDate == null) {
    return const DueInfo(status: DueStatus.unknown);
  }

  final kmLeft = dueKm == null ? null : dueKm - currentOdometer;
  final daysLeft = dueDate == null
      ? null
      : _dateOnly(dueDate).difference(_dateOnly(today)).inDays;

  var status = DueStatus.ok;
  if ((kmLeft != null && kmLeft < 0) || (daysLeft != null && daysLeft < 0)) {
    status = DueStatus.overdue;
  } else if ((kmLeft != null && kmLeft <= soonKm) ||
      (daysLeft != null && daysLeft <= soonDays)) {
    status = DueStatus.soon;
  }

  var progress = 0.0;
  if (kmLeft != null && intervalKm != null && intervalKm > 0) {
    progress = math.max(progress, (intervalKm - kmLeft) / intervalKm);
  }
  if (daysLeft != null) {
    final total =
        _dateOnly(dueDate!).difference(_dateOnly(last.date)).inDays;
    if (total > 0) progress = math.max(progress, (total - daysLeft) / total);
  }

  return DueInfo(
    dueKm: dueKm,
    dueDate: dueDate,
    kmLeft: kmLeft,
    daysLeft: daysLeft,
    progress: progress.clamp(0.0, 1.0),
    status: status,
  );
}
