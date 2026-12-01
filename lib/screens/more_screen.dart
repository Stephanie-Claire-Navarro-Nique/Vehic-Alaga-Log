import 'package:material_ui/material_ui.dart';

import '../services/auth_service.dart';
import '../widgets/confirm_dialog.dart';
import 'documents_screen.dart';
import 'reminders_screen.dart';
import 'stats_screen.dart';
import 'vehicle_list_screen.dart';

/// VIEW: the More tab. Other entries are added in the next batches.
class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  void _soon(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('This part is built in the next update.')),
    );
  }

  Future<void> _logout(BuildContext context) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Log out?',
      message: 'You can log in again any time. Your data stays saved.',
      confirmLabel: 'Log out',
    );
    if (!ok) return;
    // The app returns to the login screen by itself.
    await AuthService().signOut();
  }

  @override
  Widget build(BuildContext context) {
    final username = AuthService().username;
    return ListView(
      children: [
        ListTile(
          leading: const Icon(Icons.notifications_active_outlined),
          title: const Text('Reminders'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const RemindersScreen()),
          ),
        ),
        ListTile(
          leading: const Icon(Icons.description_outlined),
          title: const Text('Documents'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const DocumentsScreen()),
          ),
        ),
        ListTile(
          leading: const Icon(Icons.bar_chart),
          title: const Text('Stats'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const StatsScreen()),
          ),
        ),
        ListTile(
          leading: const Icon(Icons.two_wheeler),
          title: const Text('Vehicles'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const VehicleListScreen()),
          ),
        ),
        ListTile(
          leading: const Icon(Icons.settings_outlined),
          title: const Text('Settings'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _soon(context),
        ),
        ListTile(
          leading: const Icon(Icons.backup_outlined),
          title: const Text('Backup and export'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _soon(context),
        ),
        const Divider(),
        ListTile(
          leading: const Icon(Icons.account_circle_outlined),
          title: const Text('Account'),
          subtitle: Text(username.isEmpty ? 'Signed in' : username),
        ),
        ListTile(
          leading: const Icon(Icons.logout),
          title: const Text('Log out'),
          onTap: () => _logout(context),
        ),
      ],
    );
  }
}
