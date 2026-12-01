import 'package:material_ui/material_ui.dart';

import '../models/fuel_log.dart';
import '../utils/formatters.dart';
import 'network_photo.dart';

enum _FuelAction { edit, delete }

class FuelTile extends StatelessWidget {
  const FuelTile({
    super.key,
    required this.log,
    required this.kmPerLitre,
    required this.onTap,
    required this.onDelete,
  });

  final FuelLog log;
  final double? kmPerLitre; // null until two full tanks exist
  final VoidCallback onTap; // opens the edit form
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final details = [
      Formatters.date(log.date),
      Formatters.km(log.odometer),
      '${Formatters.peso(log.pricePerLiter)}/L',
      log.fullTank ? 'Full tank' : 'Partial',
    ].join(' · ');

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: ListTile(
        onTap: onTap,
        leading: log.hasImage
            ? NetworkPhoto(
                url: log.imageUrl!, height: 48, width: 48, radius: 8)
            : const CircleAvatar(child: Icon(Icons.local_gas_station)),
        title: Text(
          '${log.liters.toStringAsFixed(1)} L · ${Formatters.peso(log.totalCost)}',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(details, maxLines: 2, overflow: TextOverflow.ellipsis),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (kmPerLitre != null)
              Text(
                '${kmPerLitre!.toStringAsFixed(1)} km/L',
                style: theme.textTheme.labelLarge
                    ?.copyWith(color: theme.colorScheme.primary),
              ),
            PopupMenuButton<_FuelAction>(
              tooltip: 'More options',
              onSelected: (action) {
                if (action == _FuelAction.edit) {
                  onTap();
                } else {
                  onDelete();
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: _FuelAction.edit, child: Text('Edit')),
                PopupMenuItem(value: _FuelAction.delete, child: Text('Delete')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
