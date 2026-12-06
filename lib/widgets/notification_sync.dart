import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../controllers/document_controller.dart';
import '../controllers/reminder_controller.dart';
import '../controllers/service_controller.dart';
import '../controllers/settings_controller.dart';
import '../controllers/vehicle_controller.dart';
import '../logic/reminder_schedule.dart';
import '../services/notification_service.dart';

/// Keeps the phone's scheduled notifications in step with the data of the
/// active vehicle. It shows nothing: it only wraps the app and watches.
///
/// Notifications are refreshed for the vehicle that is open, so a vehicle
/// you have not opened for a while keeps its last schedule.
class NotificationSync extends StatefulWidget {
  const NotificationSync({super.key, required this.child});

  final Widget child;

  @override
  State<NotificationSync> createState() => _NotificationSyncState();
}

class _NotificationSyncState extends State<NotificationSync> {
  String? _lastSignature;

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final vehicles = context.watch<VehicleController>();
    final reminders = context.watch<ReminderController>();
    final services = context.watch<ServiceController>();
    final documents = context.watch<DocumentController>();
    final notifications = context.read<NotificationService>();

    if (!settings.notificationsOn) {
      if (_lastSignature != 'off') {
        _lastSignature = 'off';
        notifications.cancelAll();
      }
      return widget.child;
    }

    final vehicle = vehicles.active;
    final waiting = vehicles.isLoading ||
        reminders.isLoading ||
        services.isLoading ||
        documents.isLoading;
    if (vehicle == null || vehicle.id == null || waiting) return widget.child;

    final items = reminders.dueItems(
      vehicle: vehicle,
      records: services.allRecords,
      soonKm: settings.soonKm,
      soonDays: settings.soonDays,
    );
    final notices = planNotices(
      vehicleName: vehicle.vehicName,
      rules: [
        for (final item in items)
          if (item.rule.enabled && item.rule.id != null)
            RuleNoticeInput(
              id: item.rule.id!,
              name: item.rule.serviceName,
              info: item.info,
            ),
      ],
      documents: [
        for (final doc in documents.documents)
          if (doc.id != null)
            DocNoticeInput(
                id: doc.id!, title: doc.title, expiresOn: doc.expiresOn),
      ],
      now: DateTime.now(),
      hour: settings.reminderHour,
      minute: settings.reminderMinute,
      soonDays: settings.soonDays,
    );

    // Only talk to the phone when the plan really changed.
    final parts = notices
        .map((n) => '${n.key}@${n.when.millisecondsSinceEpoch}')
        .join(',');
    final signature = '${vehicle.id!}|$parts';
    if (signature != _lastSignature) {
      _lastSignature = signature;
      notifications.replaceForVehicle(vehicle.id!, notices);
    }
    return widget.child;
  }
}
