import 'package:material_ui/material_ui.dart';

import '../models/service_record.dart';
import '../utils/formatters.dart';
import 'network_photo.dart';

enum _TileAction { edit, delete }

class ServiceTile extends StatelessWidget {
  const ServiceTile({
    super.key,
    required this.record,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
  });

  final ServiceRecord record;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final details = [
      Formatters.date(record.date),
      if (record.odometer != null) Formatters.km(record.odometer!),
      record.isDiy ? 'DIY' : record.shop,
    ].join(' · ');

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: ListTile(
        onTap: onTap,
        leading: record.hasImage
            ? NetworkPhoto(
                url: record.imageUrl!, height: 48, width: 48, radius: 8)
            : null,
        title: Text(
          record.serviceName,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(details, maxLines: 2, overflow: TextOverflow.ellipsis),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              Formatters.peso(record.cost),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            PopupMenuButton<_TileAction>(
              tooltip: 'More options',
              onSelected: (action) {
                if (action == _TileAction.edit) {
                  onEdit();
                } else {
                  onDelete();
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: _TileAction.edit, child: Text('Edit')),
                PopupMenuItem(value: _TileAction.delete, child: Text('Delete')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
