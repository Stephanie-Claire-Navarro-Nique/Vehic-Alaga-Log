import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;

import 'backup_codec.dart';

enum PeriodType { all, day, week, month, year }

/// Which dates an export covers: everything, or one day, week (Monday to
/// Sunday), month or year around [anchor]. Plain Dart, easy to test.
class ExportPeriod {
  const ExportPeriod._(this.type, this.anchor);

  factory ExportPeriod.all() => ExportPeriod._(PeriodType.all, DateTime(2000));

  factory ExportPeriod(PeriodType type, DateTime anchor) =>
      ExportPeriod._(type, DateTime(anchor.year, anchor.month, anchor.day));

  final PeriodType type;
  final DateTime anchor;

  bool get isAll => type == PeriodType.all;

  /// First moment of the period (null for all dates).
  DateTime? get start {
    switch (type) {
      case PeriodType.all:
        return null;
      case PeriodType.day:
        return anchor;
      case PeriodType.week:
        return DateTime(anchor.year, anchor.month, anchor.day - (anchor.weekday - 1));
      case PeriodType.month:
        return DateTime(anchor.year, anchor.month, 1);
      case PeriodType.year:
        return DateTime(anchor.year, 1, 1);
    }
  }

  /// The moment right after the period (null for all dates).
  DateTime? get endExclusive {
    final s = start;
    if (s == null) return null;
    switch (type) {
      case PeriodType.all:
        return null;
      case PeriodType.day:
        return DateTime(s.year, s.month, s.day + 1);
      case PeriodType.week:
        return DateTime(s.year, s.month, s.day + 7);
      case PeriodType.month:
        return DateTime(s.year, s.month + 1, 1);
      case PeriodType.year:
        return DateTime(s.year + 1, 1, 1);
    }
  }

  bool contains(DateTime date) {
    final s = start;
    final e = endExclusive;
    if (s == null || e == null) return true;
    return !date.isBefore(s) && date.isBefore(e);
  }

  /// Keeps the documents whose [field] date is inside the period.
  List<BackupDoc> filter(List<BackupDoc> docs, String field) {
    if (isAll) return docs;
    return [
      for (final d in docs)
        if (d.data[field] is Timestamp &&
            contains((d.data[field] as Timestamp).toDate()))
          d,
    ];
  }

  static const _months = [
    'January', 'February', 'March', 'April', 'May', 'June', 'July',
    'August', 'September', 'October', 'November', 'December',
  ];

  static String _short(DateTime d) => '${_months[d.month - 1].substring(0, 3)} ${d.day}';

  /// Text for the screen and the report, for example "December 2026".
  String get label {
    switch (type) {
      case PeriodType.all:
        return 'All dates';
      case PeriodType.day:
        return '${_short(anchor)}, ${anchor.year}';
      case PeriodType.week:
        final s = start!;
        final last = DateTime(s.year, s.month, s.day + 6);
        final year = last.year == s.year ? '' : ', ${s.year}';
        return '${_short(s)}$year - ${_short(last)}, ${last.year}';
      case PeriodType.month:
        return '${_months[anchor.month - 1]} ${anchor.year}';
      case PeriodType.year:
        return '${anchor.year}';
    }
  }

  static String _two(int n) => n.toString().padLeft(2, '0');

  /// Short text for a file name, for example "2026-12" or "week-2026-12-07".
  String get fileTag {
    switch (type) {
      case PeriodType.all:
        return 'all';
      case PeriodType.day:
        return '${anchor.year}-${_two(anchor.month)}-${_two(anchor.day)}';
      case PeriodType.week:
        final s = start!;
        return 'week-${s.year}-${_two(s.month)}-${_two(s.day)}';
      case PeriodType.month:
        return '${anchor.year}-${_two(anchor.month)}';
      case PeriodType.year:
        return '${anchor.year}';
    }
  }
}
