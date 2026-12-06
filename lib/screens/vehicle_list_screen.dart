import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../controllers/vehicle_controller.dart';
import '../models/vehicle.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/empty_state.dart';
import '../widgets/type_to_confirm_dialog.dart';
import 'vehicle_form_screen.dart';

/// VIEW (READ, ARCHIVE, DELETE): all vehicles.
class VehicleListScreen extends StatelessWidget {
  const VehicleListScreen({super.key});

  static const Map<String, String> _labels = {
    'service_records': 'service records',
    'reminder_rules': 'reminder rules',
    'fuel_logs': 'fuel entries',
    'check_sessions': 'pre-trip checks',
    'documents': 'documents',
  };

  void _show(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _archive(BuildContext context, Vehicle vehicle) async {
    final controller = context.read<VehicleController>();
    final ok = await showConfirmDialog(
      context,
      title: 'Archive ${vehicle.vehicName}?',
      message: 'It disappears from the switcher and its reminders stop. '
          'All records are kept, and you can restore it later.',
      confirmLabel: 'Archive',
    );
    if (!ok) return;
    final result = await controller.archive(vehicle);
    if (context.mounted) _show(context, result.message);
  }

  Future<void> _deleteForever(BuildContext context, Vehicle vehicle) async {
    final controller = context.read<VehicleController>();
    final counts = await controller.countRelated(vehicle.id!);
    if (!context.mounted) return;

    final parts = <String>[
      for (final entry in counts.entries)
        if (entry.value > 0) '${entry.value} ${_labels[entry.key] ?? entry.key}',
    ];
    final summary = parts.isEmpty
        ? 'This vehicle has no records.'
        : 'This will also remove ${parts.join(', ')}.';

    final ok = await showTypeToConfirmDialog(
      context,
      title: 'Delete ${vehicle.vehicName} permanently?',
      message: '$summary This cannot be undone.',
      confirmText: vehicle.vehicName,
    );
    if (!ok) return;

    final result = await controller.deletePermanently(vehicle.id!);
    if (context.mounted) _show(context, result.message);
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<VehicleController>();
    final active = controller.active;
    final vehicles = controller.vehicles;
    final archived = controller.archived;

    return Scaffold(
      appBar: AppBar(title: const Text('Vehicles')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => openVehicleForm(context),
        icon: const Icon(Icons.add),
        label: const Text('Add vehicle'),
      ),
      body: (vehicles.isEmpty && archived.isEmpty)
          ? EmptyState(
              icon: Icons.directions_car,
              title: 'Add your first vehicle',
              message: 'Everything you log is saved to a vehicle.',
              actionLabel: 'Add vehicle',
              onAction: () => openVehicleForm(context),
            )
          : ListView(
              padding: const EdgeInsets.only(bottom: 88),
              children: [
                for (final v in vehicles)
                  Card(
                    margin:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    child: ListTile(
                      title: Text(v.vehicName,
                          style:
                              const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(v.subtitle),
                      onTap: () => openVehicleForm(context, v),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (v.id == active?.id)
                            const Chip(
                              avatar: Icon(Icons.check, size: 16),
                              label: Text('Active'),
                            )
                          else
                            TextButton(
                              onPressed: () => controller.setActive(v.id!),
                              child: const Text('Set active'),
                            ),
                          PopupMenuButton<String>(
                            onSelected: (value) {
                              if (value == 'edit') {
                                openVehicleForm(context, v);
                              } else {
                                _archive(context, v);
                              }
                            },
                            itemBuilder: (_) => const [
                              PopupMenuItem(value: 'edit', child: Text('Edit')),
                              PopupMenuItem(
                                  value: 'archive', child: Text('Archive')),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                if (archived.isNotEmpty) ...[
                  const Padding(
                    padding: EdgeInsets.fromLTRB(16, 16, 16, 4),
                    child: Text('Archived',
                        style: TextStyle(fontWeight: FontWeight.w600)),
                  ),
                  for (final v in archived)
                    Card(
                      margin: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 4),
                      child: ListTile(
                        title: Text(v.vehicName),
                        subtitle: Text('Archived · ${v.subtitle}'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TextButton(
                              onPressed: () async {
                                final result = await controller.restore(v);
                                if (context.mounted) {
                                  _show(context, result.message);
                                }
                              },
                              child: const Text('Restore'),
                            ),
                            TextButton(
                              onPressed: () => _deleteForever(context, v),
                              child: const Text('Delete'),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ],
            ),
    );
  }
}
