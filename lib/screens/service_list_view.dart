import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../controllers/service_controller.dart';
import '../controllers/vehicle_controller.dart';
import '../models/service_record.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/empty_state.dart';
import '../widgets/paged_list.dart';
import '../widgets/service_filter_sheet.dart';
import '../widgets/service_tile.dart';
import '../widgets/tire_loader.dart';
import 'service_detail_screen.dart';
import 'service_form_screen.dart';

/// VIEW (READ): the Services tab, the list of services of the active vehicle.
class ServiceListView extends StatelessWidget {
  const ServiceListView({super.key});

  Future<void> _delete(BuildContext context, ServiceRecord record) async {
    final controller = context.read<ServiceController>();
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete this service?',
      message: '${record.serviceName} will be removed. This cannot be undone.',
    );
    if (!confirmed || record.id == null) return;
    final result = await controller.delete(record.id!);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(result.message)));
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<ServiceController>();
    final vehicle = context.watch<VehicleController>().active;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  onChanged: controller.setQuery,
                  decoration: const InputDecoration(
                    hintText: 'Search by service, shop or note',
                    prefixIcon: Icon(Icons.search),
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                tooltip: controller.hasFilter
                    ? 'Filter (on)'
                    : 'Filter services',
                onPressed: () => showServiceFilterSheet(context),
                icon: Badge(
                  isLabelVisible: controller.hasFilter,
                  child: const Icon(Icons.filter_list),
                ),
              ),
            ],
          ),
        ),
        if (controller.hasFilter)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 8, 4),
            child: Row(
              children: [
                const Expanded(child: Text('Filter is on')),
                TextButton(
                  onPressed: controller.clearFilter,
                  child: const Text('Clear'),
                ),
              ],
            ),
          ),
        Expanded(child: _buildBody(context, controller, vehicle?.id != null)),
      ],
    );
  }

  Widget _buildBody(
      BuildContext context, ServiceController controller, bool hasVehicle) {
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

    final records = controller.records;

    if (records.isEmpty) {
      if (controller.hasAnyRecords) {
        return const EmptyState(
          icon: Icons.search_off,
          title: 'No matches',
          message: 'Try a different search or filter.',
        );
      }
      return const EmptyState(
        icon: Icons.build,
        title: 'Log your first service',
        message: 'Oil changes and repairs show up here, newest first.',
      );
    }

    final vehicles = context.read<VehicleController>();
    return PagedList(
      total: records.length,
      builder: (context, visible, footer) => ListView.builder(
        padding: const EdgeInsets.only(bottom: 88),
        itemCount: visible + (footer == null ? 0 : 1),
        itemBuilder: (context, index) {
          if (index == visible) return footer!;
          final record = records[index];
          return ServiceTile(
            record: record,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => ServiceDetailScreen(recordId: record.id!),
              ),
            ),
            onEdit: () {
              final vehicle = vehicles.byId(record.vehicleId);
              if (vehicle != null) {
                openServiceForm(context, vehicle, existing: record);
              }
            },
            onDelete: () => _delete(context, record),
          );
        },
      ),
    );
  }
}
