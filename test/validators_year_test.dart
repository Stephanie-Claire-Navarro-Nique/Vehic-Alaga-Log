import 'package:flutter_test/flutter_test.dart';
import 'package:vehic_alaga_log/utils/validators.dart';

void main() {
  final thisYear = DateTime.now().year;

  test('a year must be 1900 up to this year', () {
    expect(Validators.requiredYear('1900'), isNull);
    expect(Validators.requiredYear('$thisYear'), isNull);
    expect(Validators.requiredYear('1899'), isNotNull);
    expect(Validators.requiredYear('${thisYear + 1}'), isNotNull);
  });

  test('a year must be exactly 4 digits', () {
    expect(Validators.requiredYear('199'), isNotNull);
    expect(Validators.requiredYear('01990'), isNotNull);
    expect(Validators.requiredYear('+1990'), isNotNull);
  });

  test('required and optional years differ only when empty', () {
    expect(Validators.requiredYear(''), isNotNull);
    expect(Validators.optionalYear(''), isNull);
  });
}
