import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../controllers/document_controller.dart';
import '../controllers/reminder_controller.dart';
import '../controllers/settings_controller.dart';
import '../controllers/vehicle_controller.dart';
import '../logic/reminder_schedule.dart';
import '../models/reminder_rule.dart';
import '../models/service_record.dart';
import '../models/vehicle_document.dart';
import '../services/notification_service.dart';
import '../services/reminder_service.dart';
import '../services/service_record_service.dart';

/// Keeps the phone's scheduled notifications in step with the data of EVERY
/// vehicle, not only the one that is open. It shows nothing: it only wraps the
/// app and watches.
class NotificationSync extends StatefulWidget {
  const NotificationSync({super.key, required this.child});

  final Widget child;

  @override
  State<NotificationSync> createState() => _NotificationSyncState();
}

class _NotificationSyncState extends State<NotificationSync> {
  StreamSubscription<List<ReminderRule>>? _ruleSub;
  StreamSubscription<List<ServiceRecord>>? _recordSub;
  List<ReminderRule>? _rules; // null until loaded
  List<ServiceRecord>? _records;

  /// What is scheduled now, per vehicle (and for the license).
  final Map<String, String> _scheduled = {};
  bool _off = false;

  @override
  void initState() {
    super.initState();
    _ruleSub = ReminderService().watchAll().listen(
          (list) => setState(() => _rules = list),
          onError: (Object _) {}, // keeps the last schedule
        );
    _recordSub = ServiceRecordService().watchAll().listen(
          (list) => setState(() => _records = list),
          onError: (Object _) {},
        );
  }

  @override
  void dispose() {
    _ruleSub?.cancel();
    _recordSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final vehicles = context.watch<VehicleController>();
    final documents = context.watch<DocumentController>();
    final notifications = context.read<NotificationService>();

    if (!settings.notificationsOn) {
      if (!_off) {
        _off = true;
        _scheduled.clear();
        notifications.cancelAll();
      }
      return widget.child;
    }
    _off = false;

    final rules = _rules;
    final records = _records;
    if (rules == null ||
        records == null ||
        vehicles.isLoading ||
        vehicles.error != null ||
        documents.isLoading ||
        documents.error != null) {
      return widget.child;
    }

    List<PlannedNotice> plan(String name, List<RuleNoticeInput> ruleInputs,
            List<VehicleDocument> docs) =>
        planNotices(
          vehicleName: name,
          rules: ruleInputs,
          documents: [
            for (final doc in docs)
              if (doc.id != null)
                DocNoticeInput(
                    id: doc.id!, title: doc.title, expiresOn: doc.expiresOn),
          ],
          now: DateTime.now(),
          hour: settings.reminderHour,
          minute: settings.reminderMinute,
          soonDays: settings.soonDays,
        );

    final planned = <String, List<PlannedNotice>>{
      'license': plan('Driver license', const [], documents.licenses),
    };
    // Archived vehicles are not in this list, so their reminders are removed.
    for (final vehicle in vehicles.vehicles) {
      final id = vehicle.id;
      if (id == null) continue;
      final items = ReminderController.evaluate(
        rules: rules.where((r) => r.vehicleId == id).toList(),
        vehicle: vehicle,
        records: records.where((r) => r.vehicleId == id).toList(),
        soonKm: settings.soonKm,
        soonDays: settings.soonDays,
      );
      planned[id] = plan(
        vehicle.vehicName,
        [
          for (final item in items)
            if (item.rule.enabled && item.rule.id != null)
              RuleNoticeInput(
                id: item.rule.id!,
                name: item.rule.serviceName,
                info: item.info,
              ),
        ],
        vehicle.usesDocuments ? documents.documentsOf(id) : const [],
      );
    }

    // Only talk to the phone when a plan really changed.
    var changed = false;
    for (final entry in planned.entries) {
      final signature = entry.value
          .map((n) => '${n.key}@${n.when.millisecondsSinceEpoch}')
          .join(',');
      if (_scheduled[entry.key] != signature) {
        _scheduled[entry.key] = signature;
        changed = true;
        notifications.replaceForVehicle(entry.key, entry.value);
      }
    }
    final removed = _scheduled.keys.any((k) => !planned.containsKey(k));
    _scheduled.removeWhere((k, _) => !planned.containsKey(k));
    // Also clears vehicles deleted while the app was closed.
    if (changed || removed) notifications.keepOnly(planned.keys.toSet());
    return widget.child;
  }
}
