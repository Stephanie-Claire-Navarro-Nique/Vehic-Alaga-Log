import 'package:flutter_test/flutter_test.dart';
import 'package:vehic_alaga_log/logic/check_prefill.dart';
import 'package:vehic_alaga_log/logic/checklists.dart';
import 'package:vehic_alaga_log/models/check_session.dart';
import 'package:vehic_alaga_log/models/vehicle.dart';
import 'package:vehic_alaga_log/utils/app_constants.dart';

void main() {
  test('BLOWBAGETS has 10 items and POWDER has 6', () {
    expect(Checklists.blowbagets.items.length, 10);
    expect(Checklists.powder.items.length, 6);
  });

  test('each checklist has a hint that tells it apart', () {
    expect(Checklists.blowbagets.tagline, 'Full check · 10 items');
    expect(Checklists.powder.tagline, 'Alternative · 6 items');
    expect(Checklists.blow.tagline, 'Quick check · 4 items');
    expect(Checklists.abc.tagline, 'Bicycle check · 3 items');
  });

  test('a bicycle gets only the ABC checklist', () {
    final lists = Checklists.forVehicleType(AppConstants.typeBicycle);
    expect(lists.map((l) => l.name), ['ABC']);
  });

  test('a motorcycle gets BLOWBAGETS, POWDER and BLOW', () {
    final lists = Checklists.forVehicleType(AppConstants.typeMotorcycle);
    expect(lists.map((l) => l.name), ['BLOWBAGETS', 'POWDER', 'BLOW']);
  });

  test('open problems drop when a problem is marked fixed', () {
    final session = CheckSession(
      vehicleId: 'v1',
      checklist: 'BLOW',
      date: DateTime(2026, 1, 1),
      items: const [
        CheckItem(code: 'B', label: 'Battery', status: CheckStatus.ok),
        CheckItem(
            code: 'L',
            label: 'Lights',
            status: CheckStatus.problem,
            note: 'Left signal dim'),
      ],
    );
    expect(session.problemCount, 1);
    expect(session.openProblemCount, 1);

    final fixed = session.copyWith(
      items: [session.items[0], session.items[1].copyWith(fixed: true)],
    );
    expect(fixed.problemCount, 1);
    expect(fixed.openProblemCount, 0);
  });

  CheckSession sessionOf(String checklist, DateTime date, List<CheckItem> items) =>
      CheckSession(
          vehicleId: 'v1', checklist: checklist, date: date, items: items);

  test('same component is copied from another checklist done today', () {
    final today = DateTime(2026, 12, 13, 9);
    final blowbagets = sessionOf('BLOWBAGETS', today, const [
      CheckItem(code: 'L', label: 'Lights', status: CheckStatus.problem, note: 'Left signal dim'),
      CheckItem(code: 'W', label: 'Water', status: CheckStatus.ok),
    ]);
    final lights = CheckPrefill.carryOver(
        label: 'Lights',
        currentChecklist: 'BLOW',
        sessions: [blowbagets],
        now: DateTime(2026, 12, 13, 15));
    expect(lights!.item.status, CheckStatus.problem);
    expect(lights.item.note, 'Left signal dim');
    expect(lights.fromChecklist, 'BLOWBAGETS');

    final water = CheckPrefill.carryOver(
        label: 'water',
        currentChecklist: 'POWDER',
        sessions: [blowbagets],
        now: today);
    expect(water!.item.status, CheckStatus.ok);
  });

  test('nothing is copied from another day, the same checklist or a fixed problem', () {
    final yesterday = sessionOf('BLOWBAGETS', DateTime(2026, 12, 12), const [
      CheckItem(code: 'W', label: 'Water', status: CheckStatus.ok),
    ]);
    final fixed = sessionOf('BLOWBAGETS', DateTime(2026, 12, 13), const [
      CheckItem(code: 'L', label: 'Lights', status: CheckStatus.problem, fixed: true),
    ]);
    final now = DateTime(2026, 12, 13, 10);
    expect(CheckPrefill.carryOver(label: 'Water', currentChecklist: 'BLOW', sessions: [yesterday], now: now), isNull);
    expect(CheckPrefill.carryOver(label: 'Lights', currentChecklist: 'BLOW', sessions: [fixed], now: now), isNull);
    expect(CheckPrefill.carryOver(label: 'Lights', currentChecklist: 'BLOWBAGETS', sessions: [fixed], now: now), isNull);
  });

  test('an Other vehicle is checked only for what the owner added', () {
    const empty = Vehicle(type: AppConstants.typeOther, vehicName: 'Cart');
    expect(Checklists.forVehicle(empty), isEmpty);

    const cart = Vehicle(
      type: AppConstants.typeOther,
      vehicName: 'Cart',
      checkItems: ['Horn', 'Tires'],
    );
    final list = Checklists.forVehicle(cart).single;
    expect(list.items.map((i) => i.label), ['Horn', 'Tires']);
  });
}
