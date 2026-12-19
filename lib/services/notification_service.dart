import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../logic/reminder_schedule.dart';

/// Local notifications on this phone. They are scheduled on the phone itself,
/// so they work offline. The only file that talks to the notification plugin.
class NotificationService {
  NotificationService(this._prefs);

  final SharedPreferences _prefs;
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _ready = false;

  static const String _channelId = 'reminders';
  static const String _idsKeyPrefix = 'notice_ids_';

  static const NotificationDetails _details = NotificationDetails(
    android: AndroidNotificationDetails(
      _channelId,
      'Reminders',
      channelDescription: 'Service due dates and document expiry',
      importance: Importance.high,
      priority: Priority.high,
      icon: 'ic_stat_logo', // white logo in android/app/src/main/res/drawable-*
    ),
  );

  /// Call once at start. Never throws: if it fails, the app still works.
  Future<void> init() async {
    try {
      tzdata.initializeTimeZones();
      await _plugin.initialize(
        const InitializationSettings(
          android: AndroidInitializationSettings('ic_stat_logo'),
        ),
      );
      _ready = true;
    } catch (_) {
      _ready = false;
    }
  }

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

  /// Asks Android for permission (Android 13 and newer show a dialog).
  Future<bool> requestPermission() async {
    if (!_ready) return false;
    try {
      return await _android?.requestNotificationsPermission() ?? true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> hasPermission() async {
    if (!_ready) return false;
    try {
      return await _android?.areNotificationsEnabled() ?? true;
    } catch (_) {
      return false;
    }
  }

  /// Shows a notification right now, to check that everything works.
  Future<bool> showTest() async {
    if (!_ready) return false;
    try {
      await _plugin.show(
        1,
        'Vehic-Alaga Log',
        'Reminders are working on this phone.',
        _details,
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Replaces every scheduled notification of ONE vehicle with [notices].
  /// Other vehicles keep theirs. Ids are remembered per vehicle.
  Future<void> replaceForVehicle(
      String vehicleId, List<PlannedNotice> notices) async {
    if (!_ready) return;
    try {
      final idsKey = '$_idsKeyPrefix$vehicleId';
      for (final old in _prefs.getStringList(idsKey) ?? const <String>[]) {
        final id = int.tryParse(old);
        if (id != null) await _plugin.cancel(id);
      }

      final ids = <String>[];
      for (final notice in notices) {
        final id = noticeId(vehicleId, notice.key);
        await _plugin.zonedSchedule(
          id,
          notice.title,
          notice.body,
          // Same moment in time, whatever the phone's time zone is.
          tz.TZDateTime.from(notice.when, tz.UTC),
          _details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
        ids.add('$id');
      }
      await _prefs.setStringList(idsKey, ids);
    } catch (_) {
      // A notification problem must never break the app.
    }
  }

  /// Cancels the notifications of vehicles that are not in [vehicleIds]
  /// (deleted or archived).
  Future<void> keepOnly(Set<String> vehicleIds) async {
    if (!_ready) return;
    try {
      for (final key in _prefs.getKeys().toList()) {
        if (!key.startsWith(_idsKeyPrefix)) continue;
        if (vehicleIds.contains(key.substring(_idsKeyPrefix.length))) continue;
        for (final old in _prefs.getStringList(key) ?? const <String>[]) {
          final id = int.tryParse(old);
          if (id != null) await _plugin.cancel(id);
        }
        await _prefs.remove(key);
      }
    } catch (_) {}
  }

  /// Cancels everything this app scheduled (used when notifications are off).
  Future<void> cancelAll() async {
    if (!_ready) return;
    try {
      await _plugin.cancelAll();
      for (final key in _prefs.getKeys().toList()) {
        if (key.startsWith(_idsKeyPrefix)) await _prefs.remove(key);
      }
    } catch (_) {}
  }
}
