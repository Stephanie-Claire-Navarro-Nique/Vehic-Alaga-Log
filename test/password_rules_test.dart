import 'package:flutter_test/flutter_test.dart';
import 'package:vehic_alaga_log/utils/validators.dart';

void main() {
  group('password rules', () {
    test('a password needs at least 8 characters', () {
      expect(Validators.password(''), isNotNull);
      expect(Validators.password('1234567'), isNotNull);
      expect(Validators.password('12345678'), isNull);
    });

    test('the confirmation must match', () {
      expect(Validators.confirmPassword('', 'secret123'), isNotNull);
      expect(Validators.confirmPassword('secret124', 'secret123'), isNotNull);
      expect(Validators.confirmPassword('secret123', 'secret123'), isNull);
    });
  });
}
