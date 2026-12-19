import '../models/check_session.dart';

/// A result copied from another checklist done today on the same vehicle.
class CarriedResult {
  const CarriedResult(this.item, this.fromChecklist);
  final CheckItem item;
  final String fromChecklist;
}

/// Plain Dart helpers so the same component (Lights, Water, Oil, Battery...)
/// is not checked twice when it appears in more than one checklist.
class CheckPrefill {
  static bool sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static String _norm(String s) => s.trim().toLowerCase();

  /// The newest result for [label] from a DIFFERENT checklist done on the same
  /// day as [now]. [sessions] must be newest first. Problems that were already
  /// marked fixed are not copied, because the part may be fine now.
  static CarriedResult? carryOver({
    required String label,
    required String currentChecklist,
    required List<CheckSession> sessions,
    required DateTime now,
  }) {
    for (final session in sessions) {
      if (session.checklist == currentChecklist) continue;
      if (!sameDay(session.date, now)) continue;
      for (final item in session.items) {
        if (_norm(item.label) != _norm(label)) continue;
        if (item.status == CheckStatus.unchecked) continue;
        if (item.status == CheckStatus.problem && item.fixed) continue;
        return CarriedResult(item, session.checklist);
      }
    }
    return null;
  }

  /// True when two problems are the same issue copied between checklists:
  /// same component, same note and the same day.
  static bool sameIssue(
      CheckItem a, DateTime aDate, CheckItem b, DateTime bDate) {
    return _norm(a.label) == _norm(b.label) &&
        _norm(a.note) == _norm(b.note) &&
        sameDay(aDate, bDate);
  }
}
