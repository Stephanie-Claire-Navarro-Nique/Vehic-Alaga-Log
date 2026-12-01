// Plain Dart (no Flutter code): works out WHEN the phone should show a
// notification. Easy to unit test. The notification service only schedules
// what this file plans.

import 'due_calculator.dart';

/// One notification to show at a given moment.
class PlannedNotice {
  const PlannedNotice({
    required this.key,
    required this.when,
    required this.title,
    required this.body,
  });

  /// Stable name, for example `rule:abc:overdue`. Used to make the id.
  final String key;
  final DateTime when;
  final String title;
  final String body;
}

/// A reminder rule with its calculated status.
class RuleNoticeInput {
  const RuleNoticeInput({
    required this.id,
    required this.name,
    required this.info,
  });

  final String id;
  final String name;
  final DueInfo info;
}

/// A document with its expiry date.
class DocNoticeInput {
  const DocNoticeInput({
    required this.id,
    required this.title,
    required this.expiresOn,
  });

  final String id;
  final String title;
  final DateTime expiresOn;
}

/// Days before expiry when a document warns: 30, 14, 7 and on the day.
const List<int> documentWarningDays = [30, 14, 7, 0];

/// A number that is the same on every run (String.hashCode is not), so a
/// notification keeps its id and can be replaced or cancelled later.
int noticeId(String vehicleId, String key) {
  var hash = 0x811c9dc5; // FNV-1a, 32 bit
  for (final unit in '$vehicleId|$key'.codeUnits) {
    hash ^= unit;
    hash = (hash * 0x01000193) & 0xFFFFFFFF;
  }
  return hash & 0x7FFFFFFF; // Android wants a positive 32 bit number
}

/// The next time the clock shows [hour]:[minute]: today if it is still ahead,
/// otherwise tomorrow.
DateTime nextReminderMoment(DateTime now, int hour, int minute) {
  final today = DateTime(now.year, now.month, now.day, hour, minute);
  return today.isAfter(now)
      ? today
      : DateTime(now.year, now.month, now.day + 1, hour, minute);
}

String _dueText(DueInfo info) {
  final parts = <String>[];
  final km = info.kmLeft;
  final days = info.daysLeft;
  if (km != null) {
    parts.add(km < 0 ? '${-km} km over' : '$km km left');
  }
  if (days != null) {
    parts.add(days < 0
        ? '${-days} days over'
        : days == 0
            ? 'due today'
            : '$days days left');
  }
  return parts.join(', ');
}

/// Plans every notification for ONE vehicle.
///
/// - A rule that is overdue or due soon reminds you at the next reminder time.
/// - A rule with a date also reminds you [soonDays] before it and on the day.
/// - A document warns 30, 14 and 7 days before, and on the day.
List<PlannedNotice> planNotices({
  required String vehicleName,
  required List<RuleNoticeInput> rules,
  required List<DocNoticeInput> documents,
  required DateTime now,
  required int hour,
  required int minute,
  int soonDays = 14,
}) {
  final next = nextReminderMoment(now, hour, minute);
  DateTime at(DateTime day, int daysBefore) =>
      DateTime(day.year, day.month, day.day - daysBefore, hour, minute);

  final notices = <PlannedNotice>[];

  for (final rule in rules) {
    final info = rule.info;
    if (info.status == DueStatus.unknown) continue;

    if (info.status == DueStatus.overdue) {
      notices.add(PlannedNotice(
        key: 'rule:${rule.id}:overdue',
        when: next,
        title: '${rule.name} is overdue',
        body: '$vehicleName: ${_dueText(info)}. Log it when it is done.',
      ));
    } else if (info.status == DueStatus.soon) {
      notices.add(PlannedNotice(
        key: 'rule:${rule.id}:soon',
        when: next,
        title: '${rule.name} is due soon',
        body: '$vehicleName: ${_dueText(info)}.',
      ));
    }

    final due = info.dueDate;
    if (due != null) {
      final before = at(due, soonDays);
      if (before.isAfter(now)) {
        notices.add(PlannedNotice(
          key: 'rule:${rule.id}:before',
          when: before,
          title: '${rule.name} is due in $soonDays days',
          body: '$vehicleName: plan the service.',
        ));
      }
      final onDay = at(due, 0);
      if (onDay.isAfter(now)) {
        notices.add(PlannedNotice(
          key: 'rule:${rule.id}:day',
          when: onDay,
          title: '${rule.name} is due today',
          body: '$vehicleName: time to do it.',
        ));
      }
    }
  }

  for (final doc in documents) {
    for (final days in documentWarningDays) {
      final when = at(doc.expiresOn, days);
      if (!when.isAfter(now)) continue;
      notices.add(PlannedNotice(
        key: 'doc:${doc.id}:$days',
        when: when,
        title: days == 0
            ? '${doc.title} expires today'
            : '${doc.title} expires in $days days',
        body: '$vehicleName: renew it in time.',
      ));
    }
  }

  notices.sort((a, b) => a.when.compareTo(b.when));
  return notices;
}
