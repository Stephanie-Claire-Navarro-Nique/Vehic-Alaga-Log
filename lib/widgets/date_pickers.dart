import 'package:material_ui/material_ui.dart';

import '../utils/birthday_input.dart';

/// Calendar for the birthday answer. Writes MM-DD-YYYY, the same format as
/// before, so answers saved earlier still work.
Future<void> pickBirthday(
    BuildContext context, TextEditingController answer) async {
  final picked = await showDatePicker(
    context: context,
    initialDate: DateTime(2000),
    firstDate: DateTime(firstBirthYear),
    lastDate: DateTime(lastBirthYear, 12, 31),
    initialDatePickerMode: DatePickerMode.year,
    helpText: 'Choose your birthday',
  );
  if (picked == null) return;
  answer.text = formatBirthday(picked);
}

/// A grid of years only.
Future<void> pickYear(
    BuildContext context, TextEditingController controller) async {
  final now = DateTime.now().year;
  final current = int.tryParse(controller.text) ?? now;
  final picked = await showDialog<int>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Choose year'),
      content: SizedBox(
        width: 300,
        height: 300,
        child: YearPicker(
          firstDate: DateTime(1900),
          lastDate: DateTime(now),
          selectedDate: DateTime(current.clamp(1900, now)),
          onChanged: (date) => Navigator.of(ctx).pop(date.year),
        ),
      ),
    ),
  );
  if (picked != null) controller.text = '$picked';
}
