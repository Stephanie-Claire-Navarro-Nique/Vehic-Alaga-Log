import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../controllers/check_controller.dart';
import '../controllers/document_controller.dart';
import '../controllers/fuel_controller.dart';
import '../controllers/reminder_controller.dart';
import '../controllers/service_controller.dart';
import '../controllers/settings_controller.dart';
import '../models/vehicle.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/due_card.dart';
import '../widgets/expiring_card.dart';
import '../widgets/odometer_sheet.dart';
import 'checks_view.dart';
import 'documents_screen.dart';
import 'reminders_screen.dart';
import 'service_form_screen.dart';

/// VIEW: the Home tab, a summary of the active vehicle.
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key, required this.vehicle});

  final Vehicle vehicle;

  @override
  Widget build(BuildContext context) {
    final services = context.watch<ServiceController>();
    final reminders = context.watch<ReminderController>();
    final fuel = context.watch<FuelController>();
    final checks = context.watch<CheckController>();
    final documents = context.watch<DocumentController>();
    final settings = context.watch<SettingsController>();
    final openProblems = checks.openProblems;
    final items =
        reminders.dueItems(
      vehicle: vehicle,
      records: services.allRecords,
      soonKm: settings.soonKm,
      soonDays: settings.soonDays,
    );
    final urgent = reminders.mostUrgent(items);
    final last = services.lastService;
    final theme = Theme.of(context);
    final expiring = [
      ...documents.licenses,
      if (vehicle.usesDocuments) ...documents.vehicleDocuments,
    ]..sort((a, b) => a.expiresOn.compareTo(b.expiresOn));

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (vehicle.usesOdometer)
          Container(
            margin: const EdgeInsets.all(4),
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.teal, AppColors.tealDeep],
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Odometer',
                          style: theme.textTheme.labelLarge
                              ?.copyWith(color: AppColors.cream)),
                      const SizedBox(height: 4),
                      Text(
                        Formatters.km(vehicle.odometer),
                        style: theme.textTheme.headlineMedium?.copyWith(
                            color: Colors.white, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
                FilledButton.icon(
                  onPressed: () => showOdometerSheet(context, vehicle),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.cream,
                    foregroundColor: AppColors.charcoal,
                  ),
                  icon: const Icon(Icons.edit),
                  label: const Text('Update'),
                ),
              ],
            ),
          )
        else
          const Card(
            child: ListTile(
              leading: Icon(Icons.pedal_bike),
              title: Text('No odometer for bicycles'),
              subtitle: Text('Reminders run on time only.'),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
          child: Text('Most urgent', style: theme.textTheme.labelLarge),
        ),
        if (urgent != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 0),
            child: DueCard(
              item: urgent,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const RemindersScreen()),
              ),
              onLogService: () => openServiceForm(context, vehicle,
                  serviceName: urgent.rule.serviceName),
            ),
          )
        else
          Card(
            child: ListTile(
              leading: const Icon(Icons.notifications_none),
              title: const Text('Nothing is due yet'),
              subtitle: const Text(
                  'Log a service that has a reminder rule to see its status.'),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const RemindersScreen()),
              ),
            ),
          ),
        Row(
          children: [
            Expanded(
              child: _StatCard(
                label: 'This month',
                value: Formatters.peso(services.thisMonthCost),
              ),
            ),
            Expanded(
              child: _StatCard(
                label: 'Last service',
                value: last == null ? 'None yet' : Formatters.date(last.date),
              ),
            ),
          ],
        ),
        if (vehicle.usesOdometer)
          Row(
            children: [
              Expanded(
                child: _StatCard(
                  label: 'Last km/L',
                  value: fuel.stats.last == null
                      ? 'No data yet'
                      : '${fuel.stats.last!.toStringAsFixed(1)} km/L',
                ),
              ),
              Expanded(
                child: _StatCard(
                  label: 'Fuel this month',
                  value: Formatters.peso(fuel.thisMonthCost),
                ),
              ),
            ],
          ),
        Card(
          child: ListTile(
            leading: Icon(
              openProblems.isEmpty
                  ? Icons.check_circle_outline
                  : Icons.warning_amber_rounded,
              color: openProblems.isEmpty ? null : theme.colorScheme.error,
            ),
            title: const Text('Open problems'),
            subtitle: Text(openProblems.isEmpty
                ? 'None. Run a pre-trip check to be sure.'
                : openProblems.map((p) => p.item.label).toSet().join(', ')),
            trailing: openProblems.isEmpty
                ? null
                : Text('${openProblems.length}',
                    style: theme.textTheme.titleMedium),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const ChecksScreen()),
            ),
          ),
        ),
        if (expiring.isNotEmpty)
          ExpiringCard(
            documents: expiring,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const DocumentsScreen()),
            ),
          ),
        if (last != null)
          Card(
            child: ListTile(
              title: Text(last.serviceName),
              subtitle: Text(
                  '${Formatters.date(last.date)} · ${last.isDiy ? 'DIY' : last.shop}'),
              trailing: Text(Formatters.peso(last.cost)),
            ),
          ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const ChecksScreen()),
                ),
                icon: const Icon(Icons.fact_check_outlined),
                label: const Text('Pre-trip check'),
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton.icon(
              onPressed: () => openServiceForm(context, vehicle),
              icon: const Icon(Icons.add),
              label: const Text('Add service'),
            ),
          ],
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.label, required this.value});

  final String label;
  final String value;

  IconData get _icon {
    if (label.contains('km/L')) return Icons.speed;
    if (label.contains('Fuel')) return Icons.local_gas_station;
    if (label.contains('service')) return Icons.build;
    return Icons.payments;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: theme.colorScheme.secondaryContainer,
              child: Icon(_icon,
                  size: 20, color: theme.colorScheme.onSecondaryContainer),
            ),
            const SizedBox(height: 10),
            Text(label, style: theme.textTheme.labelMedium),
            const SizedBox(height: 4),
            Text(value, style: theme.textTheme.titleMedium),
          ],
        ),
      ),
    );
  }
}
