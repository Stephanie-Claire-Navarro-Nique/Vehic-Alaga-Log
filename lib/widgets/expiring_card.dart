import 'package:material_ui/material_ui.dart';

import '../logic/document_status.dart';
import '../models/vehicle_document.dart';
import '../utils/formatters.dart';
import 'document_tile.dart';

/// Home card: the documents that expire first, each with a status chip
/// (color, icon AND word).
class ExpiringCard extends StatelessWidget {
  const ExpiringCard({
    super.key,
    required this.documents,
    required this.onTap,
    this.max = 3,
  });

  /// Soonest expiry first.
  final List<VehicleDocument> documents;
  final VoidCallback onTap;
  final int max;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final today = DateTime.now();
    final shown = documents.take(max).toList();

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text('Expiring soon',
                        style: theme.textTheme.titleSmall),
                  ),
                  const Icon(Icons.chevron_right),
                ],
              ),
              const SizedBox(height: 8),
              for (final doc in shown)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Icon(documentIcon(doc.type), size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(doc.title),
                            Text(
                              Formatters.date(doc.expiresOn),
                              style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                      DocumentChip(
                        info: documentStatus(
                            expiresOn: doc.expiresOn, today: today),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
