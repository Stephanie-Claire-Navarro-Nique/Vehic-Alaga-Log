import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../controllers/service_controller.dart';
import '../controllers/vehicle_controller.dart';
import '../models/service_record.dart';
import '../utils/formatters.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/network_photo.dart';
import 'service_form_screen.dart';

/// VIEW (READ one): the full record, with Edit and Delete.
class ServiceDetailScreen extends StatelessWidget {
  const ServiceDetailScreen({super.key, required this.recordId});

  final String recordId;

  Future<void> _delete(BuildContext context, ServiceRecord record) async {
    final controller = context.read<ServiceController>();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);

    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete this service?',
      message: '${record.serviceName} will be removed. This cannot be undone.',
    );
    if (!confirmed) return;

    final result = await controller.delete(recordId);
    messenger.showSnackBar(SnackBar(content: Text(result.message)));
    if (result.success) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final record = context
        .select<ServiceController, ServiceRecord?>((c) => c.byId(recordId));

    if (record == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Service')),
        body: const Center(child: Text('This record no longer exists.')),
      );
    }

    final vehicle = context.read<VehicleController>().byId(record.vehicleId);

    return Scaffold(
      appBar: AppBar(
        title: Text(record.serviceName),
        actions: [
          if (vehicle != null)
            IconButton(
              tooltip: 'Edit',
              icon: const Icon(Icons.edit),
              onPressed: () => openServiceForm(context, vehicle, existing: record),
            ),
          IconButton(
            tooltip: 'Delete',
            icon: const Icon(Icons.delete),
            onPressed: () => _delete(context, record),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (record.hasImage) ...[
            NetworkPhoto(
                url: record.imageUrl!, height: 220, width: double.infinity),
            const SizedBox(height: 16),
          ],
          _DetailRow('Vehicle', vehicle?.vehicName ?? 'Unknown'),
          _DetailRow('Service', record.serviceName),
          _DetailRow('Date', Formatters.date(record.date)),
          _DetailRow(
            'Odometer',
            record.odometer == null
                ? 'Not recorded'
                : Formatters.km(record.odometer!),
          ),
          _DetailRow('Cost', Formatters.peso(record.cost)),
          _DetailRow('Shop', record.isDiy ? 'DIY' : record.shop),
          _DetailRow('Note', record.note.isEmpty ? 'None' : record.note),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: theme.textTheme.labelMedium
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          const SizedBox(height: 2),
          Text(value, style: theme.textTheme.bodyLarge),
          const Divider(height: 16),
        ],
      ),
    );
  }
}
