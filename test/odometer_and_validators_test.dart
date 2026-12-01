import 'package:flutter_test/flutter_test.dart';
import 'package:vehic_alaga_log/utils/fuel_validators.dart';
import 'package:vehic_alaga_log/utils/odometer_validator.dart';
import 'package:vehic_alaga_log/utils/validators.dart';

void main() {
  group('OdometerValidator', () {
    test('a lower reading is too low', () {
      expect(OdometerValidator.check(newReading: 900, current: 1000),
          OdometerCheck.tooLow);
    });

    test('a normal reading is ok', () {
      expect(OdometerValidator.check(newReading: 1200, current: 1000),
          OdometerCheck.ok);
    });

    test('a huge jump is flagged', () {
      expect(OdometerValidator.check(newReading: 9000, current: 1000),
          OdometerCheck.bigJump);
    });
  });

  group('Validators', () {
    test('required rejects empty text', () {
      expect(Validators.required('  ', field: 'Name'), isNotNull);
      expect(Validators.required('Oil change', field: 'Name'), isNull);
    });

    test('cost rejects empty, negative and non-numbers', () {
      expect(Validators.cost(''), isNotNull);
      expect(Validators.cost('-5'), isNotNull);
      expect(Validators.cost('abc'), isNotNull);
      expect(Validators.cost('0'), isNull);
      expect(Validators.cost('450.50'), isNull);
    });

    test('odometer must be whole kilometers', () {
      expect(Validators.requiredOdometer(''), isNotNull);
      expect(Validators.requiredOdometer('12.5'), isNotNull);
      expect(Validators.requiredOdometer('20950'), isNull);
    });

    test('username rules', () {
      expect(Validators.username('ab'), isNotNull);
      expect(Validators.username('juan dela'), isNotNull);
      expect(Validators.username('juan_01'), isNull);
    });
  });

  group('FuelValidators', () {
    test('liters must be more than 0', () {
      expect(FuelValidators.liters('0'), isNotNull);
      expect(FuelValidators.liters('abc'), isNotNull);
      expect(FuelValidators.liters('8.5'), isNull);
    });

    test('price must be more than 0', () {
      expect(FuelValidators.pricePerLiter(''), isNotNull);
      expect(FuelValidators.pricePerLiter('62.5'), isNull);
    });
  });
}
