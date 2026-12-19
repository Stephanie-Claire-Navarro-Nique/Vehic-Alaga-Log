import 'package:flutter_test/flutter_test.dart';
import 'package:vehic_alaga_log/logic/choice_defaults.dart';
import 'package:vehic_alaga_log/utils/app_constants.dart';

void main() {
  const types = [
    AppConstants.typeMotorcycle,
    AppConstants.typeCar,
    AppConstants.typeBicycle,
    AppConstants.typeOther,
  ];

  test('makes differ for each vehicle type', () {
    expect(defaultChoices('make', AppConstants.typeMotorcycle),
        ['Honda', 'Kawasaki', 'Suzuki', 'Yamaha']);
    expect(defaultChoices('make', AppConstants.typeCar),
        ['Honda', 'Mitsubishi', 'Nissan', 'Toyota']);
    expect(defaultChoices('make', AppConstants.typeBicycle), ['Giant', 'Trek']);
  });

  test('an Other vehicle starts with no makes or models', () {
    expect(defaultChoices('make', AppConstants.typeOther), isEmpty);
    expect(defaultChoices('model', AppConstants.typeOther), isEmpty);
  });

  test('motorcycle and car models are different lists', () {
    final motor = defaultChoices('model', AppConstants.typeMotorcycle);
    final car = defaultChoices('model', AppConstants.typeCar);
    expect(motor, contains('Click 150'));
    expect(car, contains('Vios'));
    expect(motor, isNot(contains('Vios')));
    expect(car, isNot(contains('Click 150')));
  });

  test('a bicycle has no models to start with', () {
    expect(defaultChoices('model', AppConstants.typeBicycle), isEmpty);
  });

  test('service names come from the templates of the vehicle type', () {
    for (final type in types) {
      expect(defaultChoices('service', type),
          AppConstants.serviceSuggestions(type));
    }
    expect(defaultChoices('service', AppConstants.typeMotorcycle),
        contains('Engine oil'));
    expect(defaultChoices('service', AppConstants.typeBicycle),
        contains('Chain clean and lube'));
  });

  test('document titles are the three vehicle papers', () {
    for (final type in types) {
      expect(defaultChoices('document', type),
          ['Registration', 'Insurance', 'Emission test']);
    }
  });

  test('the driver license is never a dropdown item', () {
    for (final type in types) {
      expect(defaultChoices('document', type), isNot(contains('Driver license')));
    }
  });

  test('vehicle names and unknown lists start empty', () {
    for (final type in types) {
      expect(defaultChoices('name', type), isEmpty);
      expect(defaultChoices('something else', type), isEmpty);
    }
  });

  test('no list has the same item twice', () {
    for (final kind in ['make', 'model', 'service', 'document']) {
      for (final type in types) {
        final items = defaultChoices(kind, type);
        expect(items.toSet().length, items.length, reason: '$kind $type');
      }
    }
  });

  test('a returned list can be changed without changing the next one', () {
    final first = defaultChoices('service', AppConstants.typeCar);
    first.add('Wash');
    first.remove('Coolant');
    expect(defaultChoices('service', AppConstants.typeCar),
        AppConstants.serviceSuggestions(AppConstants.typeCar));
  });
}
