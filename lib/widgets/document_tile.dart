import 'package:material_ui/material_ui.dart';

import '../logic/document_status.dart';
import '../logic/due_calculator.dart' show DueStatus;
import '../models/vehicle_document.dart';
import '../utils/formatters.dart';
import 'status_chip.dart';

enum _DocAction { edit, delete }

IconData documentIcon(String type) {
  switch (type) {
    case DocumentTypes.registration:
      return Icons.description_outlined;
    case DocumentTypes.insurance:
      return Icons.shield_outlined;
    case DocumentTypes.license:
      return Icons.badge_outlined;
    case DocumentTypes.emission:
      return Icons.eco_outlined;
    default:
      return Icons.folder_outlined;
  }
}

Color documentColor(DocStatus status, Brightness brightness) {
  switch (status) {
    case DocStatus.ok:
      return StatusChip.colorFor(DueStatus.ok, brightness);
    case DocStatus.soon:
      return StatusChip.colorFor(DueStatus.soon, brightness);
    case DocStatus.expired:
      return StatusChip.colorFor(DueStatus.overdue, brightness);
  }
}

/// A status with a color, an icon AND a word, so color is never the only signal.
class DocumentChip extends StatelessWidget {
  const DocumentChip({super.key, required this.info});

  final DocumentStatus info;

  @override
  Widget build(BuildContext context) {
    final color = documentColor(info.status, Theme.of(context).brightness);
    final IconData icon;
    switch (info.status) {
      case DocStatus.ok:
        icon = Icons.check_circle_outline;
      case DocStatus.soon:
        icon = Icons.warning_amber_rounded;
      case DocStatus.expired:
        icon = Icons.error_outline;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 4),
          Text(info.chipText,
              style: TextStyle(
                  color: color, fontSize: 12, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

class DocumentTile extends StatelessWidget {
  const DocumentTile({
    super.key,
    required this.document,
    required this.onTap,
    required this.onDelete,
  });

  final VehicleDocument document;
  final VoidCallback onTap; // opens the edit form
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final info =
        documentStatus(expiresOn: document.expiresOn, today: DateTime.now());
    final color = documentColor(info.status, Theme.of(context).brightness);
    final subtitle = [
      'Expires ${Formatters.date(document.expiresOn)}',
      if (document.note.trim().isNotEmpty) document.note.trim(),
    ].join(' · ');

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: ListTile(
        onTap: onTap,
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.14),
          child: Icon(documentIcon(document.type), color: color),
        ),
        title: Text(
          document.title,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            DocumentChip(info: info),
            PopupMenuButton<_DocAction>(
              tooltip: 'More options',
              onSelected: (action) {
                if (action == _DocAction.edit) {
                  onTap();
                } else {
                  onDelete();
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: _DocAction.edit, child: Text('Edit')),
                PopupMenuItem(value: _DocAction.delete, child: Text('Delete')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
