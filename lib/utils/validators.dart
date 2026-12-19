import '../logic/recovery_crypto.dart';

/// Input validation used by the forms (returns an error text, or null if OK).
class Validators {
  static String? required(String? value,
      {required String field, int max = 60}) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return '$field is required';
    if (text.length > max) return '$field must be $max characters or less';
    return null;
  }

  static String? optionalText(String? value,
      {required String field, int max = 200}) {
    if ((value?.trim().length ?? 0) > max) {
      return '$field must be $max characters or less';
    }
    return null;
  }

  static String? optionalYear(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return null;
    final maxYear = DateTime.now().year;
    if (!RegExp(r'^\d{4}$').hasMatch(text)) {
      return 'Year must be 4 digits (example: 2021)';
    }
    final year = int.parse(text);
    if (year < 1900 || year > maxYear) {
      return 'Year must be between 1900 and $maxYear';
    }
    return null;
  }

  static String? requiredYear(String? value) {
    if ((value ?? '').trim().isEmpty) return 'Year is required';
    return optionalYear(value);
  }

  static String? optionalOdometer(String? value) {
    final text = (value ?? '').trim().replaceAll(',', '');
    if (text.isEmpty) return null;
    final km = int.tryParse(text);
    if (km == null) return 'Enter whole kilometers, numbers only';
    if (km < 0) return 'Odometer cannot be negative';
    if (km > 2000000) return 'That odometer looks too high';
    return null;
  }

  static String? requiredOdometer(String? value) {
    if ((value ?? '').trim().isEmpty) return 'Odometer is required';
    return optionalOdometer(value);
  }

  static String? cost(String? value) {
    final text = (value ?? '').trim().replaceAll(',', '');
    if (text.isEmpty) return 'Cost is required (use 0 if it was free)';
    final amount = double.tryParse(text);
    if (amount == null) return 'Enter a valid amount';
    if (amount < 0) return 'Cost cannot be negative';
    if (amount > 10000000) return 'That amount looks too high';
    return null;
  }

  /// Optional whole number between 1 and [max] (used for intervals).
  static String? optionalPositiveInt(String? value,
      {required String field, int max = 1000000}) {
    final text = (value ?? '').trim().replaceAll(',', '');
    if (text.isEmpty) return null;
    final n = int.tryParse(text);
    if (n == null) return '$field must be a whole number';
    if (n < 1) return '$field must be at least 1';
    if (n > max) return '$field is too large';
    return null;
  }

  static String? username(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return 'Username is required';
    if (text.length < 3) return 'Username must be at least 3 characters';
    if (text.length > 20) return 'Username must be 20 characters or less';
    if (!RegExp(r'^[a-zA-Z0-9_]+$').hasMatch(text)) {
      return 'Use only letters, numbers and underscore';
    }
    return null;
  }

  static String? password(String? value) {
    final text = value ?? '';
    if (text.isEmpty) return 'Password is required';
    if (text.length < 8) return 'Password must be at least 8 characters';
    return null;
  }

  static String? confirmPassword(String? value, String original) {
    if ((value ?? '').isEmpty) return 'Confirm your password';
    if (value != original) return 'Passwords do not match';
    return null;
  }

  /// The answer to the recovery question (at least 3 letters or digits once
  /// spaces and punctuation are ignored).
  static String? securityAnswer(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return 'Answer is required';
    if (text.length > 60) return 'Answer must be 60 characters or less';
    if (normalizeAnswer(text).length < 3) {
      return 'Use at least 3 letters or numbers';
    }
    return null;
  }
}
