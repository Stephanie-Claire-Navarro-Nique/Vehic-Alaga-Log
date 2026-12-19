import 'package:flutter_test/flutter_test.dart';
import 'package:vehic_alaga_log/utils/birthday_input.dart';

void main() {
  group('formatBirthday', () {
    test('writes month, day and year with dashes', () {
      expect(formatBirthday(DateTime(2005, 12, 24)), '12-24-2005');
    });

    test('adds a zero to a single-digit month and day', () {
      expect(formatBirthday(DateTime(2001, 5, 4)), '05-04-2001');
    });

    test('the first and last allowed days keep four-digit years', () {
      expect(formatBirthday(DateTime(firstBirthYear, 1, 1)), '01-01-1900');
      expect(formatBirthday(DateTime(lastBirthYear, 12, 31)), '12-31-2008');
    });
  });

  group('a date from the calendar is always accepted', () {
    test('sample dates', () {
      final dates = [
        DateTime(firstBirthYear, 1, 1),
        DateTime(1999, 2, 3),
        DateTime(2000, 2, 29),
        DateTime(2005, 12, 24),
        DateTime(lastBirthYear, 12, 31),
      ];
      for (final d in dates) {
        expect(birthdayError(formatBirthday(d)), isNull, reason: '$d');
      }
    });
  });

  group('birthdayError', () {
    test('a good typed date has no error', () {
      expect(birthdayError('05-14-2001'), isNull);
    });

    test('an empty or missing answer is rejected', () {
      expect(birthdayError(''), isNotNull);
      expect(birthdayError(null), isNotNull);
    });

    test('the wrong format is rejected', () {
      expect(birthdayError('5-14-2001'), isNotNull);
      expect(birthdayError('05142001'), isNotNull);
      expect(birthdayError('2001-05-14'), isNotNull);
    });

    test('a year before 1900 or after 2008 is rejected', () {
      expect(birthdayError('01-01-1899'), contains('1900'));
      expect(birthdayError('01-01-2009'), contains('2008'));
    });

    test('a date that does not exist is rejected', () {
      expect(birthdayError('02-30-2000'), 'That date does not exist');
      expect(birthdayError('13-01-2000'), 'That date does not exist');
      expect(birthdayError('02-29-2001'), 'That date does not exist');
    });

    test('February 29 of a leap year is accepted', () {
      expect(birthdayError('02-29-2000'), isNull);
    });

    test('spaces around the answer are ignored', () {
      expect(birthdayError(' 05-14-2001 '), isNull);
    });
  });
}
