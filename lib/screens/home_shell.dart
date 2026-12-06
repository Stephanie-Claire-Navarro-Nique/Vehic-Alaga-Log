import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../controllers/vehicle_controller.dart';
import '../models/vehicle.dart';
import '../utils/app_constants.dart';
import '../widgets/empty_state.dart';
import '../widgets/vehicle_switcher.dart';
import 'checks_view.dart';
import 'dashboard_screen.dart';
import 'fuel_form_screen.dart';
import 'fuel_list_view.dart';
import 'more_screen.dart';
import 'service_form_screen.dart';
import 'service_list_view.dart';
import 'vehicle_form_screen.dart';

class _TabInfo {
  const _TabInfo(this.key, this.label, this.icon, this.selectedIcon);
  final String key;
  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

/// VIEW: the app frame with the bottom navigation bar and the vehicle switcher.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  String _tab = 'home';

  Widget _body(BuildContext context, VehicleController vehicles, String key) {
    if (vehicles.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (vehicles.error != null) {
      return EmptyState(
        icon: Icons.cloud_off,
        title: 'Something went wrong',
        message: vehicles.error!,
        actionLabel: 'Try again',
        onAction: vehicles.retry,
      );
    }
    if (key == 'more') return const MoreScreen();

    final Vehicle? vehicle = vehicles.active;
    if (vehicle == null) {
      return EmptyState(
        icon: Icons.directions_car,
        title: 'Add your first vehicle',
        message: 'Everything you log is saved to a vehicle.',
        actionLabel: 'Add vehicle',
        onAction: () => openVehicleForm(context),
      );
    }

    switch (key) {
      case 'services':
        return const ServiceListView();
      case 'fuel':
        return const FuelListView();
      case 'checks':
        return const ChecksView();
      default:
        return DashboardScreen(vehicle: vehicle);
    }
  }

  @override
  Widget build(BuildContext context) {
    final vehicles = context.watch<VehicleController>();
    final vehicle = vehicles.active;

    final tabs = <_TabInfo>[
      const _TabInfo('home', 'Home', Icons.home_outlined, Icons.home),
      const _TabInfo('services', 'Services', Icons.build_outlined, Icons.build),
      // A bicycle has no fuel, so the Fuel tab is hidden for it.
      if (vehicle == null || vehicle.type != AppConstants.typeBicycle)
        const _TabInfo('fuel', 'Fuel', Icons.local_gas_station_outlined,
            Icons.local_gas_station),
      const _TabInfo(
          'checks', 'Checks', Icons.fact_check_outlined, Icons.fact_check),
      const _TabInfo('more', 'More', Icons.more_horiz, Icons.more_horiz),
    ];

    var index = tabs.indexWhere((t) => t.key == _tab);
    if (index < 0) index = 0;
    final current = tabs[index];

    return Scaffold(
      appBar: AppBar(
        // The logo is shown on the Home tab; other tabs show their name only.
        title: current.key == 'home'
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(7),
                    child: Image.asset(
                      'assets/images/logo.png',
                      height: 28,
                      width: 28,
                      semanticLabel: 'Vehic-Alaga Log logo',
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(current.label),
                ],
              )
            : Text(current.label),
        actions: const [VehicleSwitcher(), SizedBox(width: 8)],
      ),
      body: _body(context, vehicles, current.key),
      floatingActionButton: (current.key == 'services' && vehicle != null)
          ? FloatingActionButton.extended(
              onPressed: () => openServiceForm(context, vehicle),
              icon: const Icon(Icons.add),
              label: const Text('Add service'),
            )
          : (current.key == 'fuel' && vehicle != null)
              ? FloatingActionButton.extended(
                  onPressed: () => openFuelForm(context, vehicle),
                  icon: const Icon(Icons.add),
                  label: const Text('Add fuel'),
                )
              : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (i) => setState(() => _tab = tabs[i].key),
        destinations: [
          for (final t in tabs)
            NavigationDestination(
              icon: Icon(t.icon),
              selectedIcon: Icon(t.selectedIcon),
              label: t.label,
            ),
        ],
      ),
    );
  }
}
