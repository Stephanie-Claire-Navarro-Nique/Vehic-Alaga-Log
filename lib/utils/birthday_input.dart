import 'package:flutter/services.dart';

/// Birthday answers are typed as MM-DD-YYYY.
const int firstBirthYear = 1900;
const int lastBirthYear = 2008;

/// The calendar date written as MM-DD-YYYY, the format of the saved answer.
String formatBirthday(DateTime date) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(date.month)}-${two(date.day)}-${date.year}';
}

/// Keeps digits only (8 at most) and puts the dashes in by itself.
class BirthdayInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    var digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length > 8) digits = digits.substring(0, 8);
    final out = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i == 2 || i == 4) out.write('-');
      out.write(digits[i]);
    }
    final text = out.toString();
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}

/// Null when [value] is a real date from 1900 to 2008, else what is wrong.
String? birthdayError(String? value) {
  final match =
      RegExp(r'^(\d{2})-(\d{2})-(\d{4})$').firstMatch(value?.trim() ?? '');
  if (match == null) return 'Type your birthday as MM-DD-YYYY';
  final month = int.parse(match.group(1)!);
  final day = int.parse(match.group(2)!);
  final year = int.parse(match.group(3)!);
  if (year < firstBirthYear || year > lastBirthYear) {
    return 'The year must be from $firstBirthYear to $lastBirthYear';
  }
  final date = DateTime(year, month, day);
  if (date.month != month || date.day != day) {
    return 'That date does not exist';
  }
  return null;
}
