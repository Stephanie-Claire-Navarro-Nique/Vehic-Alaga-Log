import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../controllers/document_controller.dart';
import '../controllers/vehicle_controller.dart';
import '../models/vehicle.dart';
import '../models/vehicle_document.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/document_tile.dart';
import '../widgets/empty_state.dart';
import '../widgets/tire_loader.dart';
import '../widgets/vehicle_switcher.dart';
import 'document_form_screen.dart';

/// VIEW (READ): the documents of the active vehicle, soonest expiry first.
class DocumentsScreen extends StatelessWidget {
  const DocumentsScreen({super.key});

  Future<void> _delete(BuildContext context, VehicleDocument doc) async {
    final controller = context.read<DocumentController>();
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete this document?',
      message: '${doc.title} will be removed. This cannot be undone.',
    );
    if (!confirmed || doc.id == null) return;
    final result = await controller.delete(doc.id!);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(result.message)));
  }

  Widget _heading(BuildContext context, String text) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Text(text, style: Theme.of(context).textTheme.titleSmall),
      );

  Widget _note(BuildContext context, String text) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        child: Text(
          text,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      );

  Widget _tile(BuildContext context, Vehicle? vehicle, VehicleDocument doc) =>
      DocumentTile(
        document: doc,
        onTap: () => openDocumentForm(context, vehicle, existing: doc),
        onDelete: () => _delete(context, doc),
      );

  Widget _body(BuildContext context, DocumentController controller) {
    final vehicle = context.watch<VehicleController>().active;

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

    final licenses = controller.licenses;
    final papers = controller.vehicleDocuments;

    return ListView(
      padding: const EdgeInsets.only(bottom: 88),
      children: [
        _heading(context, 'Driver license'),
        _note(context, 'Saved once and used for all your vehicles.'),
        for (final doc in licenses) _tile(context, vehicle, doc),
        if (licenses.isEmpty)
          ListTile(
            leading: const Icon(Icons.add_card),
            title: const Text('Add driver license'),
            onTap: () => openDocumentForm(context, vehicle, license: true),
          ),
        const Divider(),
        if (vehicle == null)
          _note(context, 'Add a vehicle to save its papers.')
        else ...[
          _heading(context, '${vehicle.vehicName} papers'),
          if (!vehicle.usesDocuments)
            _note(context, 'This vehicle has no papers to track.')
          else if (papers.isEmpty)
            _note(context, 'No papers yet. Tap Add document to start.')
          else ...[
            if (controller.attentionCount(papers) > 0)
              _note(
                  context,
                  controller.attentionCount(papers) == 1
                      ? '1 document needs attention.'
                      : '${controller.attentionCount(papers)} documents need attention.'),
            for (final doc in papers) _tile(context, vehicle, doc),
          ],
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<DocumentController>();
    final vehicle = context.watch<VehicleController>().active;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Documents'),
        actions: const [VehicleSwitcher(), SizedBox(width: 8)],
      ),
      body: _body(context, controller),
      floatingActionButton: (vehicle != null && vehicle.usesDocuments)
          ? FloatingActionButton.extended(
              onPressed: () => openDocumentForm(context, vehicle),
              icon: const Icon(Icons.add),
              label: const Text('Add document'),
            )
          : null,
    );
  }
}
