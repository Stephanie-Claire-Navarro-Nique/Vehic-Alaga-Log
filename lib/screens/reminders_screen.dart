import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../controllers/reminder_controller.dart';
import '../controllers/service_controller.dart';
import '../controllers/settings_controller.dart';
import '../controllers/vehicle_controller.dart';
import '../models/vehicle.dart';
import '../utils/app_constants.dart';
import '../widgets/due_card.dart';
import '../widgets/empty_state.dart';
import '../widgets/tire_loader.dart';
import 'rule_form_screen.dart';
import 'service_form_screen.dart';

/// VIEW: every reminder rule of the active vehicle with its next due point.
class RemindersScreen extends StatelessWidget {
  const RemindersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final Vehicle? vehicle = context.watch<VehicleController>().active;
    final reminders = context.watch<ReminderController>();
    final services = context.watch<ServiceController>();

    return Scaffold(
      appBar: AppBar(title: const Text('Reminders')),
      floatingActionButton: vehicle == null
          ? null
          : FloatingActionButton.extended(
              onPressed: () => openRuleForm(context, vehicle),
              icon: const Icon(Icons.add),
              label: const Text('Add rule'),
            ),
      body: vehicle == null
          ? const EmptyState(
              icon: Icons.two_wheeler,
              title: 'Add a vehicle first',
              message: 'Reminders belong to a vehicle.',
            )
          : _body(context, vehicle, reminders, services),
    );
  }

  Widget _body(BuildContext context, Vehicle vehicle,
      ReminderController reminders, ServiceController services) {
    if (reminders.isLoading) {
      return const Center(child: TireLoader());
    }
    if (reminders.error != null) {
      return EmptyState(
        icon: Icons.cloud_off,
        title: 'Something went wrong',
        message: reminders.error!,
        actionLabel: 'Try again',
        onAction: reminders.retry,
      );
    }
    if (reminders.rules.isEmpty) {
      final hasTemplates = AppConstants.templatesFor(vehicle.type).isNotEmpty;
      return EmptyState(
        icon: Icons.notifications,
        title: 'Set up your first reminder',
        message: 'Pick a service and how often it repeats.',
        actionLabel: hasTemplates ? 'Add suggested rules' : 'Add rule',
        onAction: () async {
          if (hasTemplates) {
            final result = await reminders.addTemplates(vehicle);
            if (!context.mounted) return;
            ScaffoldMessenger.of(context)
                .showSnackBar(SnackBar(content: Text(result.message)));
          } else {
            openRuleForm(context, vehicle);
          }
        },
      );
    }

    final settings = context.watch<SettingsController>();
    final items = reminders.dueItems(
      vehicle: vehicle,
      records: services.allRecords,
      soonKm: settings.soonKm,
      soonDays: settings.soonDays,
    );

    return ListView.builder(
      padding: const EdgeInsets.only(top: 8, bottom: 88),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        return DueCard(
          item: item,
          onTap: () => openRuleForm(context, vehicle, item.rule),
          onLogService: () => openServiceForm(context, vehicle,
              serviceName: item.rule.serviceName),
          onToggle: (value) async {
            final result = await reminders.setEnabled(item.rule, value);
            if (!result.success && context.mounted) {
              ScaffoldMessenger.of(context)
                  .showSnackBar(SnackBar(content: Text(result.message)));
            }
          },
        );
      },
    );
  }
}
