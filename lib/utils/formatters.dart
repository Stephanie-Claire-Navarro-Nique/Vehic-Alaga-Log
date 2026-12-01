import 'package:intl/intl.dart';

class Formatters {
  static final DateFormat _date = DateFormat('MMM d, y');
  static final NumberFormat _peso =
      NumberFormat.currency(locale: 'en_PH', symbol: '₱');
  static final NumberFormat _number = NumberFormat.decimalPattern();

  static String date(DateTime d) => _date.format(d);
  static String peso(double value) => _peso.format(value);
  static String km(int value) => '${_number.format(value)} km';
}
