import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../controllers/fuel_controller.dart';
import '../controllers/vehicle_controller.dart';
import '../models/fuel_log.dart';
import '../utils/formatters.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/empty_state.dart';
import '../widgets/fuel_tile.dart';
import '../widgets/paged_list.dart';
import '../widgets/tire_loader.dart';
import 'fuel_form_screen.dart';

/// VIEW (READ): the Fuel tab, the fill-ups of the active vehicle with km/L.
class FuelListView extends StatelessWidget {
  const FuelListView({super.key});

  Future<void> _delete(BuildContext context, FuelLog log) async {
    final controller = context.read<FuelController>();
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete this fuel entry?',
      message:
          '${log.liters.toStringAsFixed(1)} L on ${Formatters.date(log.date)} '
          'will be removed. This cannot be undone.',
    );
    if (!confirmed || log.id == null) return;
    final result = await controller.delete(log.id!);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(result.message)));
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<FuelController>();
    final vehicles = context.watch<VehicleController>();
    final vehicle = vehicles.active;

    if (controller.isLoading) {
      return const Center(child: TireLoader());
    }

    if (controller.error != null) {
      return EmptyState(
        icon: Icons.cloud_off,
        title: 'Something went wrong',
        message: controller.error!,
        actionLabel: 'Try again',
        onAction: controller.retry,
      );
    }

    if (!controller.hasAny) {
      return EmptyState(
        icon: Icons.local_gas_station,
        title: 'Log your first fill-up',
        message: 'Add each tank to see your km/L and fuel spending.',
        actionLabel: vehicle == null ? null : 'Add fuel',
        onAction:
            vehicle == null ? null : () => openFuelForm(context, vehicle),
      );
    }

    final logs = controller.logs;
    final stats = controller.stats;
    final theme = Theme.of(context);

    String kmPerLitreText(double? value) =>
        value == null ? 'No data yet' : '${value.toStringAsFixed(1)} km/L';

    final trend = stats.improving;

    return PagedList(
      total: logs.length,
      builder: (context, visible, footer) => ListView.builder(
      padding: const EdgeInsets.only(bottom: 88),
      itemCount: visible + 1 + (footer == null ? 0 : 1),
      itemBuilder: (context, index) {
        if (index > visible) return footer!;
        if (index == 0) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
            child: Row(
              children: [
                Expanded(
                  child: _StatCard(
                    label: 'Last km/L',
                    value: kmPerLitreText(stats.last) +
                        (trend == null ? '' : (trend ? ' ↑' : ' ↓')),
                    theme: theme,
                  ),
                ),
                Expanded(
                  child: _StatCard(
                    label: 'Average km/L',
                    value: kmPerLitreText(stats.average),
                    theme: theme,
                  ),
                ),
                Expanded(
                  child: _StatCard(
                    label: 'This month',
                    value: Formatters.peso(controller.thisMonthCost),
                    theme: theme,
                  ),
                ),
              ],
            ),
          );
        }

        final log = logs[index - 1];
        return FuelTile(
          log: log,
          kmPerLitre: controller.kmPerLitreOf(log.id),
          onTap: () {
            final v = vehicles.byId(log.vehicleId);
            if (v != null) openFuelForm(context, v, existing: log);
          },
          onDelete: () => _delete(context, log),
        );
      },
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard(
      {required this.label, required this.value, required this.theme});

  final String label;
  final String value;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 4),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: theme.textTheme.labelSmall),
            const SizedBox(height: 4),
            Text(value, style: theme.textTheme.titleSmall),
          ],
        ),
      ),
    );
  }
}
