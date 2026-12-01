import 'package:flutter_test/flutter_test.dart';
import 'package:vehic_alaga_log/logic/due_calculator.dart';
import 'package:vehic_alaga_log/logic/reminder_schedule.dart';

void main() {
  group('noticeId', () {
    test('is the same every time and never negative', () {
      expect(noticeId('v1', 'doc:a:7'), noticeId('v1', 'doc:a:7'));
      expect(noticeId('v1', 'doc:a:7'), isNonNegative);
    });

    test('differs by key and by vehicle', () {
      expect(noticeId('v1', 'doc:a:7'), isNot(noticeId('v1', 'doc:a:14')));
      expect(noticeId('v1', 'doc:a:7'), isNot(noticeId('v2', 'doc:a:7')));
    });
  });

  group('nextReminderMoment', () {
    test('is today when the time is still ahead', () {
      final result = nextReminderMoment(DateTime(2026, 12, 1, 7, 0), 8, 0);
      expect(result, DateTime(2026, 12, 1, 8, 0));
    });

    test('is tomorrow when the time has passed', () {
      final result = nextReminderMoment(DateTime(2026, 12, 1, 9, 0), 8, 0);
      expect(result, DateTime(2026, 12, 2, 8, 0));
    });

    test('is tomorrow at exactly the reminder time', () {
      final result = nextReminderMoment(DateTime(2026, 12, 1, 8, 0), 8, 0);
      expect(result, DateTime(2026, 12, 2, 8, 0));
    });
  });

  group('planNotices', () {
    final now = DateTime(2026, 12, 1, 10, 0);

    List<PlannedNotice> plan({
      List<RuleNoticeInput> rules = const [],
      List<DocNoticeInput> documents = const [],
    }) =>
        planNotices(
          vehicleName: 'Click 150',
          rules: rules,
          documents: documents,
          now: now,
          hour: 8,
          minute: 0,
        );

    test('a document warns 14, 7 days before and on the day (30 passed)', () {
      final notices = plan(documents: [
        DocNoticeInput(
            id: 'd1', title: 'Registration', expiresOn: DateTime(2026, 12, 21)),
      ]);
      expect(notices.map((n) => n.key),
          ['doc:d1:14', 'doc:d1:7', 'doc:d1:0']);
      expect(notices.first.when, DateTime(2026, 12, 7, 8, 0));
      expect(notices.last.title, 'Registration expires today');
    });

    test('an expired document plans nothing', () {
      final notices = plan(documents: [
        DocNoticeInput(
            id: 'd1', title: 'Emission', expiresOn: DateTime(2026, 10, 1)),
      ]);
      expect(notices, isEmpty);
    });

    test('an overdue rule reminds at the next reminder time', () {
      final notices = plan(rules: const [
        RuleNoticeInput(
          id: 'r1',
          name: 'Engine oil',
          info: DueInfo(status: DueStatus.overdue, kmLeft: -100),
        ),
      ]);
      expect(notices, hasLength(1));
      expect(notices.single.key, 'rule:r1:overdue');
      expect(notices.single.when, DateTime(2026, 12, 2, 8, 0));
      expect(notices.single.title, 'Engine oil is overdue');
      expect(notices.single.body, contains('100 km over'));
    });

    test('a rule with no record yet plans nothing', () {
      final notices = plan(rules: const [
        RuleNoticeInput(
          id: 'r1',
          name: 'Battery check',
          info: DueInfo(status: DueStatus.unknown),
        ),
      ]);
      expect(notices, isEmpty);
    });

    test('a rule with a future date warns before and on the day', () {
      final notices = plan(rules: [
        RuleNoticeInput(
          id: 'r1',
          name: 'Chain clean and lube',
          info: DueInfo(
            status: DueStatus.ok,
            dueDate: DateTime(2026, 12, 31),
            daysLeft: 30,
          ),
        ),
      ]);
      expect(notices.map((n) => n.key), ['rule:r1:before', 'rule:r1:day']);
      expect(notices.first.when, DateTime(2026, 12, 17, 8, 0));
      expect(notices.last.when, DateTime(2026, 12, 31, 8, 0));
    });

    test('notices are sorted by time', () {
      final notices = plan(
        rules: const [
          RuleNoticeInput(
            id: 'r1',
            name: 'Engine oil',
            info: DueInfo(status: DueStatus.overdue, kmLeft: -5),
          ),
        ],
        documents: [
          DocNoticeInput(
              id: 'd1', title: 'Insurance', expiresOn: DateTime(2026, 12, 8)),
        ],
      );
      final times = notices.map((n) => n.when).toList();
      final sorted = [...times]..sort();
      expect(times, sorted);
    });
  });
}
