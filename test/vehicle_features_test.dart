import 'package:flutter_test/flutter_test.dart';
import 'package:vehic_alaga_log/models/vehicle.dart';
import 'package:vehic_alaga_log/utils/app_constants.dart';

void main() {
  test('a bicycle has no distance, fuel or documents', () {
    const v = Vehicle(type: AppConstants.typeBicycle, vehicName: 'Bike');
    expect(v.usesOdometer, isFalse);
    expect(v.usesFuel, isFalse);
    expect(v.usesDocuments, isFalse);
  });

  test('a motorcycle and a car use everything', () {
    for (final type in [AppConstants.typeMotorcycle, AppConstants.typeCar]) {
      final v = Vehicle(type: type, vehicName: 'Ride');
      expect(v.usesOdometer, isTrue);
      expect(v.usesFuel, isTrue);
      expect(v.usesDocuments, isTrue);
    }
  });

  test('an Other vehicle follows what the owner chose', () {
    const v = Vehicle(
      type: AppConstants.typeOther,
      vehicName: 'E-scooter',
      trackDistance: true,
      trackFuel: false,
      trackDocuments: false,
    );
    expect(v.usesOdometer, isTrue);
    expect(v.usesFuel, isFalse);
    expect(v.usesDocuments, isFalse);
    expect(v.toMap()['usesFuel'], isFalse);
  });

  test('an older Other vehicle with nothing chosen keeps everything on', () {
    const v = Vehicle(type: AppConstants.typeOther, vehicName: 'Old');
    expect(v.usesOdometer, isTrue);
    expect(v.usesFuel, isTrue);
    expect(v.usesDocuments, isTrue);
  });

  test('the license is never one of the vehicle papers', () {
    const v = Vehicle(type: AppConstants.typeCar, vehicName: 'Car');
    expect(v.documentTypes.contains('License'), isFalse);
  });

  test('an Other vehicle offers only the papers chosen', () {
    const v = Vehicle(
      type: AppConstants.typeOther,
      vehicName: 'E-bike',
      trackDocuments: true,
      trackedPapers: ['Insurance'],
    );
    expect(v.documentTypes, ['Insurance', 'Other']);
  });
}
