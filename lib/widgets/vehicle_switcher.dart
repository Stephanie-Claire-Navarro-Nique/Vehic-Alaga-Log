import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../controllers/vehicle_controller.dart';
import '../models/vehicle.dart';
import '../screens/vehicle_list_screen.dart';

/// Top bar button that shows the active vehicle and lets the owner change it.
class VehicleSwitcher extends StatelessWidget {
  const VehicleSwitcher({super.key});

  Future<void> _open(BuildContext context) {
    final controller = context.read<VehicleController>();
    final navigator = Navigator.of(context);
    return showModalBottomSheet<void>(
      context: context,
      builder: (ctx) {
        final active = controller.active;
        final vehicles = controller.vehicles;
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Text('Choose vehicle',
                    style: TextStyle(fontWeight: FontWeight.w600)),
              ),
              for (final Vehicle v in vehicles)
                ListTile(
                  leading: Icon(_iconFor(v.type)),
                  title: Text(v.vehicName),
                  subtitle: Text(v.subtitle),
                  trailing: v.id == active?.id
                      ? const Icon(Icons.check_circle)
                      : null,
                  onTap: () async {
                    await controller.setActive(v.id!);
                    if (ctx.mounted) Navigator.of(ctx).pop();
                  },
                ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.settings),
                title: const Text('Manage vehicles'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  navigator.push(MaterialPageRoute(
                      builder: (_) => const VehicleListScreen()));
                },
              ),
            ],
          ),
        );
      },
    );
  }

  static IconData _iconFor(String type) {
    switch (type) {
      case 'Car':
        return Icons.directions_car;
      case 'Bicycle':
        return Icons.pedal_bike;
      case 'Motorcycle':
        return Icons.two_wheeler;
      default:
        return Icons.commute;
    }
  }

  @override
  Widget build(BuildContext context) {
    final active = context.watch<VehicleController>().active;
    if (active == null) return const SizedBox.shrink();
    return TextButton(
      onPressed: () => _open(context),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(active.vehicName, overflow: TextOverflow.ellipsis),
          ),
          const Icon(Icons.arrow_drop_down),
        ],
      ),
    );
  }
}
