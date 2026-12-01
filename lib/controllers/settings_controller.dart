import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode, TimeOfDay;
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/app_constants.dart';

/// CONTROLLER: the owner's settings, saved on this phone (SharedPreferences).
class SettingsController extends ChangeNotifier {
  SettingsController(this._prefs) {
    _soonKm = _prefs.getInt(_kSoonKm) ?? AppConstants.soonKm;
    _soonDays = _prefs.getInt(_kSoonDays) ?? AppConstants.soonDays;
    _hour = _prefs.getInt(_kHour) ?? 8;
    _minute = _prefs.getInt(_kMinute) ?? 0;
    _notificationsOn = _prefs.getBool(_kNotifications) ?? false;
    _themeMode = _themeFrom(_prefs.getString(_kTheme));
  }

  static const String _kSoonKm = 'settings_soon_km';
  static const String _kSoonDays = 'settings_soon_days';
  static const String _kHour = 'settings_reminder_hour';
  static const String _kMinute = 'settings_reminder_minute';
  static const String _kNotifications = 'settings_notifications';
  static const String _kTheme = 'settings_theme';

  /// The choices shown in Settings.
  static const List<int> soonKmChoices = [200, 300, 500, 1000, 1500];
  static const List<int> soonDaysChoices = [7, 14, 21, 30];

  final SharedPreferences _prefs;

  late int _soonKm;
  late int _soonDays;
  late int _hour;
  late int _minute;
  late bool _notificationsOn;
  late ThemeMode _themeMode;

  int get soonKm => _soonKm;
  int get soonDays => _soonDays;
  int get reminderHour => _hour;
  int get reminderMinute => _minute;
  TimeOfDay get reminderTime => TimeOfDay(hour: _hour, minute: _minute);
  bool get notificationsOn => _notificationsOn;
  ThemeMode get themeMode => _themeMode;

  static ThemeMode _themeFrom(String? name) {
    switch (name) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  static String themeLabel(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return 'Light';
      case ThemeMode.dark:
        return 'Dark';
      case ThemeMode.system:
        return 'System';
    }
  }

  Future<void> setSoonKm(int km) async {
    _soonKm = km;
    notifyListeners();
    await _prefs.setInt(_kSoonKm, km);
  }

  Future<void> setSoonDays(int days) async {
    _soonDays = days;
    notifyListeners();
    await _prefs.setInt(_kSoonDays, days);
  }

  Future<void> setReminderTime(TimeOfDay time) async {
    _hour = time.hour;
    _minute = time.minute;
    notifyListeners();
    await _prefs.setInt(_kHour, time.hour);
    await _prefs.setInt(_kMinute, time.minute);
  }

  Future<void> setNotificationsOn(bool on) async {
    _notificationsOn = on;
    notifyListeners();
    await _prefs.setBool(_kNotifications, on);
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    notifyListeners();
    await _prefs.setString(_kTheme, mode.name);
  }
}
