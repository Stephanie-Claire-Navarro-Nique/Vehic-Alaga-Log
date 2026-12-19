import 'package:flutter_test/flutter_test.dart';
import 'package:vehic_alaga_log/logic/document_status.dart';

void main() {
  group('typeForTitle', () {
    test('the three ready-made titles give their own type', () {
      expect(DocumentTypes.typeForTitle('Registration'),
          DocumentTypes.registration);
      expect(
          DocumentTypes.typeForTitle('Insurance'), DocumentTypes.insurance);
      expect(
          DocumentTypes.typeForTitle('Emission test'), DocumentTypes.emission);
    });

    test('any other title is Other', () {
      expect(DocumentTypes.typeForTitle('Parking permit'), DocumentTypes.other);
      expect(DocumentTypes.typeForTitle('Insurance Policy'),
          DocumentTypes.other);
    });

    test('an empty title is Other', () {
      expect(DocumentTypes.typeForTitle(''), DocumentTypes.other);
    });

    test('the match is exact, so a different spelling is Other', () {
      expect(DocumentTypes.typeForTitle('registration'), DocumentTypes.other);
    });

    test('the driver license title is not a vehicle paper', () {
      expect(DocumentTypes.typeForTitle('Driver license'), DocumentTypes.other);
    });

    test('every default title of a vehicle paper maps back to its type', () {
      for (final type in DocumentTypes.forVehicles) {
        final title = DocumentTypes.defaultTitle(type);
        if (title.isEmpty) continue;
        expect(DocumentTypes.typeForTitle(title), type);
      }
    });
  });

  group('hiddenTitles', () {
    test('a vehicle that keeps every paper hides nothing', () {
      expect(DocumentTypes.hiddenTitles(DocumentTypes.forVehicles), isEmpty);
    });

    test('a vehicle that keeps only registration hides the other two', () {
      expect(DocumentTypes.hiddenTitles([DocumentTypes.registration]),
          {'Insurance', 'Emission test'});
    });

    test('a vehicle that keeps no paper hides all three titles', () {
      expect(DocumentTypes.hiddenTitles([]),
          {'Registration', 'Insurance', 'Emission test'});
    });

    test('the Other type never hides an empty title', () {
      expect(DocumentTypes.hiddenTitles([]), isNot(contains('')));
    });
  });
}
