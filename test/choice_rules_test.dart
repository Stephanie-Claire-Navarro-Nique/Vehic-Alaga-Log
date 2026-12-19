import 'package:flutter_test/flutter_test.dart';
import 'package:vehic_alaga_log/logic/choice_rules.dart';

void main() {
  final list = ['Honda', 'Suzuki', 'Yamaha'];

  group('add', () {
    test('adds the item and keeps A to Z order', () {
      expect(addChoice(list, 'Kawasaki'),
          ['Honda', 'Kawasaki', 'Suzuki', 'Yamaha']);
    });

    test('order ignores capital letters', () {
      expect(addChoice(['banana', 'Cherry'], 'apple'),
          ['apple', 'banana', 'Cherry']);
    });

    test('trims spaces around the new item', () {
      expect(addChoice(list, '  Kymco '), contains('Kymco'));
    });

    test('does not change the list it was given', () {
      addChoice(list, 'Kawasaki');
      expect(list, ['Honda', 'Suzuki', 'Yamaha']);
    });
  });

  group('edit', () {
    test('renames one item and keeps order', () {
      expect(editChoice(list, 'Suzuki', 'Aprilia'),
          ['Aprilia', 'Honda', 'Yamaha']);
    });

    test('does not change the list it was given', () {
      editChoice(list, 'Suzuki', 'Aprilia');
      expect(list, ['Honda', 'Suzuki', 'Yamaha']);
    });
  });

  group('delete', () {
    test('removes only that item', () {
      expect(deleteChoice(list, 'Suzuki'), ['Honda', 'Yamaha']);
    });

    test('deleting an item that is not there changes nothing', () {
      expect(deleteChoice(list, 'Vespa'), list);
    });

    test('the last item can be deleted', () {
      expect(deleteChoice(['Honda'], 'Honda'), isEmpty);
    });
  });

  group('duplicates', () {
    test('same name is taken, even with other capital letters', () {
      expect(choiceTaken(list, 'honda'), isTrue);
      expect(choiceTaken(list, 'YAMAHA'), isTrue);
    });

    test('spaces around the name are ignored', () {
      expect(choiceTaken(list, '  Honda  '), isTrue);
    });

    test('a new name is not taken', () {
      expect(choiceTaken(list, 'Kawasaki'), isFalse);
    });

    test('an item may keep its own name while editing', () {
      expect(choiceTaken(list, 'Honda', old: 'Honda'), isFalse);
    });

    test('an item cannot take the name of another item', () {
      expect(choiceTaken(list, 'Suzuki', old: 'Honda'), isTrue);
    });
  });
}
