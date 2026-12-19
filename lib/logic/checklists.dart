import '../models/vehicle.dart';
import '../utils/app_constants.dart';

class ChecklistItem {
  const ChecklistItem(this.code, this.label);
  final String code;
  final String label;
}

class Checklist {
  const Checklist(this.name, this.items, {this.kind = ''});
  final String name;
  final List<ChecklistItem> items;

  /// A short hint that tells the lists apart, for example "Quick check".
  final String kind;

  /// For example "Quick check · 4 items".
  String get tagline {
    final count = '${items.length} items';
    return kind.isEmpty ? count : '$kind · $count';
  }

  /// For example "Petrol · Oil · Water".
  String get description => items.map((i) => i.label).join(' · ');
}

/// The built-in pre-trip checklists (plain Dart, no Flutter code).
class Checklists {
  static const blowbagets = Checklist('BLOWBAGETS', [
    ChecklistItem('B', 'Battery'),
    ChecklistItem('L', 'Lights'),
    ChecklistItem('O', 'Oil'),
    ChecklistItem('W', 'Water'),
    ChecklistItem('B', 'Brakes'),
    ChecklistItem('A', 'Air'),
    ChecklistItem('G', 'Gas'),
    ChecklistItem('E', 'Engine'),
    ChecklistItem('T', 'Tires'),
    ChecklistItem('S', 'Self'),
  ], kind: 'Full check');

  static const powder = Checklist('POWDER', [
    ChecklistItem('P', 'Petrol'),
    ChecklistItem('O', 'Oil'),
    ChecklistItem('W', 'Water'),
    ChecklistItem('D', 'Damage'),
    ChecklistItem('E', 'Electrics'),
    ChecklistItem('R', 'Rubber'),
  ], kind: 'Alternative');

  static const blow = Checklist('BLOW', [
    ChecklistItem('B', 'Battery'),
    ChecklistItem('L', 'Lights'),
    ChecklistItem('O', 'Oil'),
    ChecklistItem('W', 'Water'),
  ], kind: 'Quick check');

  /// A bicycle has no engine, so it gets a short checklist of its own.
  static const abc = Checklist('ABC', [
    ChecklistItem('A', 'Air'),
    ChecklistItem('B', 'Brakes'),
    ChecklistItem('C', 'Chain'),
  ], kind: 'Bicycle check');

  /// Name of the list an owner builds for an "Other" vehicle.
  static const String customName = 'MY CHECKLIST';

  /// Common items offered while building that list.
  static const List<String> suggestions = [
    'Battery',
    'Lights',
    'Brakes',
    'Tires',
    'Chain',
    'Oil',
    'Water',
    'Horn',
    'Mirrors',
    'Charger',
  ];

  /// Turns the owner's item names into a checklist.
  static Checklist custom(List<String> labels) => Checklist(customName, [
        for (final label in labels)
          ChecklistItem(label.substring(0, 1).toUpperCase(), label),
      ], kind: 'Your own list');

  static List<Checklist> forVehicle(Vehicle vehicle) {
    if (vehicle.type != AppConstants.typeOther) {
      final all = forVehicleType(vehicle.type);
      final picked = [
        for (final list in all)
          if (vehicle.checklistNames?.contains(list.name) ?? true) list,
      ];
      // Nothing matches (for example the type was changed): show them all.
      return picked.isEmpty ? all : picked;
    }
    final items = vehicle.checkItems ?? const <String>[];
    return items.isEmpty ? const [] : [custom(items)];
  }

  static List<Checklist> forVehicleType(String type) {
    if (type == AppConstants.typeBicycle) return const [abc];
    return const [blowbagets, powder, blow];
  }

  static Checklist? byName(String name) {
    for (final list in const [blowbagets, powder, blow, abc]) {
      if (list.name == name) return list;
    }
    return null;
  }
}
