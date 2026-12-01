import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../controllers/document_controller.dart';
import '../controllers/vehicle_controller.dart';
import '../models/vehicle_document.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/document_tile.dart';
import '../widgets/empty_state.dart';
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

  Widget _body(BuildContext context, DocumentController controller) {
    final vehicles = context.watch<VehicleController>();
    final vehicle = vehicles.active;

    if (vehicle == null) {
      return const EmptyState(
        icon: Icons.two_wheeler,
        title: 'Add a vehicle first',
        message: 'Documents are saved to a vehicle.',
      );
    }
    if (controller.isLoading) {
      return const Center(child: CircularProgressIndicator());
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
        icon: Icons.description_outlined,
        title: 'Track your first document',
        message: 'Registration, insurance and license expiry dates show up here.',
        actionLabel: 'Add document',
        onAction: () => openDocumentForm(context, vehicle),
      );
    }

    final docs = controller.documents;
    final attention = controller.attentionCount;
    final theme = Theme.of(context);

    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 88, top: 8),
      itemCount: docs.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Text(
              attention == 0
                  ? 'All documents are up to date.'
                  : attention == 1
                      ? '1 document needs attention.'
                      : '$attention documents need attention.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: attention == 0
                    ? theme.colorScheme.onSurfaceVariant
                    : theme.colorScheme.error,
                fontWeight: attention == 0 ? null : FontWeight.w600,
              ),
            ),
          );
        }
        final doc = docs[index - 1];
        return DocumentTile(
          document: doc,
          onTap: () => openDocumentForm(context, vehicle, existing: doc),
          onDelete: () => _delete(context, doc),
        );
      },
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
      floatingActionButton: (vehicle != null && controller.hasAny)
          ? FloatingActionButton.extended(
              onPressed: () => openDocumentForm(context, vehicle),
              icon: const Icon(Icons.add),
              label: const Text('Add document'),
            )
          : null,
    );
  }
}
