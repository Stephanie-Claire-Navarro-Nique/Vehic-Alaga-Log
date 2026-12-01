import 'package:flutter_test/flutter_test.dart';
import 'package:vehic_alaga_log/logic/checklists.dart';
import 'package:vehic_alaga_log/models/check_session.dart';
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
}
