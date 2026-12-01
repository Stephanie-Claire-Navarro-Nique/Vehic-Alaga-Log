/// Input validation for the fuel form (returns an error text, or null if OK).
class FuelValidators {
  static String? liters(String? value) {
    final text = (value ?? '').trim().replaceAll(',', '');
    if (text.isEmpty) return 'Liters is required';
    final amount = double.tryParse(text);
    if (amount == null) return 'Enter a valid number';
    if (amount <= 0) return 'Liters must be more than 0';
    if (amount > 1000) return 'That many liters looks too high';
    return null;
  }

  static String? pricePerLiter(String? value) {
    final text = (value ?? '').trim().replaceAll(',', '');
    if (text.isEmpty) return 'Price per liter is required';
    final amount = double.tryParse(text);
    if (amount == null) return 'Enter a valid amount';
    if (amount <= 0) return 'Price must be more than 0';
    if (amount > 1000) return 'That price looks too high';
    return null;
  }
}
