import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:flutter_test/flutter_test.dart';
import 'package:vehic_alaga_log/logic/backup_codec.dart';
import 'package:vehic_alaga_log/logic/export_period.dart';

BackupDoc docOn(String id, DateTime d) =>
    BackupDoc(id, {'date': Timestamp.fromDate(d)});

void main() {
  test('all dates keeps everything', () {
    final p = ExportPeriod.all();
    expect(p.isAll, isTrue);
    expect(p.contains(DateTime(1999, 1, 1)), isTrue);
    expect(p.label, 'All dates');
    expect(p.fileTag, 'all');
  });

  test('a day covers only that day', () {
    final p = ExportPeriod(PeriodType.day, DateTime(2026, 12, 13, 15, 30));
    expect(p.contains(DateTime(2026, 12, 13, 0, 0)), isTrue);
    expect(p.contains(DateTime(2026, 12, 13, 23, 59)), isTrue);
    expect(p.contains(DateTime(2026, 12, 14)), isFalse);
    expect(p.contains(DateTime(2026, 12, 12, 23, 59)), isFalse);
    expect(p.label, 'Dec 13, 2026');
    expect(p.fileTag, '2026-12-13');
  });

  test('a week runs Monday to Sunday', () {
    final sunday = ExportPeriod(PeriodType.week, DateTime(2026, 12, 13));
    expect(sunday.start, DateTime(2026, 12, 7));
    expect(sunday.contains(DateTime(2026, 12, 7)), isTrue);
    expect(sunday.contains(DateTime(2026, 12, 13, 23)), isTrue);
    expect(sunday.contains(DateTime(2026, 12, 14)), isFalse);
    expect(sunday.contains(DateTime(2026, 12, 6, 23)), isFalse);
    expect(sunday.label, 'Dec 7 - Dec 13, 2026');
    expect(sunday.fileTag, 'week-2026-12-07');

    final overYear = ExportPeriod(PeriodType.week, DateTime(2026, 12, 30));
    expect(overYear.label, 'Dec 28, 2026 - Jan 3, 2027');
    expect(overYear.contains(DateTime(2027, 1, 3)), isTrue);
  });

  test('a month and a year cover their whole range', () {
    final month = ExportPeriod(PeriodType.month, DateTime(2026, 12, 20));
    expect(month.contains(DateTime(2026, 12, 1)), isTrue);
    expect(month.contains(DateTime(2026, 12, 31, 23, 59)), isTrue);
    expect(month.contains(DateTime(2027, 1, 1)), isFalse);
    expect(month.label, 'December 2026');
    expect(month.fileTag, '2026-12');

    final year = ExportPeriod(PeriodType.year, DateTime(2026, 6, 1));
    expect(year.contains(DateTime(2026, 1, 1)), isTrue);
    expect(year.contains(DateTime(2026, 12, 31)), isTrue);
    expect(year.contains(DateTime(2027, 1, 1)), isFalse);
    expect(year.label, '2026');
  });

  test('filter keeps only the documents inside the period', () {
    final docs = [
      docOn('a', DateTime(2026, 12, 2)),
      docOn('b', DateTime(2026, 11, 30)),
      BackupDoc('c', {}), // no date
    ];
    final month = ExportPeriod(PeriodType.month, DateTime(2026, 12, 1));
    expect(month.filter(docs, 'date').map((d) => d.id), ['a']);
    expect(ExportPeriod.all().filter(docs, 'date').length, 3);
  });
}
