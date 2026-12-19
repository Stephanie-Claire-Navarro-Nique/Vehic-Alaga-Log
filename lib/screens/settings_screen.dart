import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../controllers/settings_controller.dart';
import '../controllers/vehicle_controller.dart';
import '../services/auth_service.dart';
import '../services/notification_service.dart';
import '../widgets/confirm_dialog.dart';
import 'choice_lists_screen.dart';

/// VIEW: the settings of the app. They are saved on this phone.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<int?> _pickNumber(
    BuildContext context, {
    required String title,
    required List<int> choices,
    required int current,
    required String unit,
  }) {
    return showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(title),
        children: [
          for (final value in choices)
            ListTile(
              title: Text('$value $unit'),
              trailing: value == current ? const Icon(Icons.check) : null,
              onTap: () => Navigator.of(ctx).pop(value),
            ),
        ],
      ),
    );
  }

  Future<void> _pickTheme(
      BuildContext context, SettingsController settings) async {
    final picked = await showDialog<ThemeMode>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Theme'),
        children: [
          for (final mode in ThemeMode.values)
            ListTile(
              title: Text(SettingsController.themeLabel(mode)),
              trailing:
                  mode == settings.themeMode ? const Icon(Icons.check) : null,
              onTap: () => Navigator.of(ctx).pop(mode),
            ),
        ],
      ),
    );
    if (picked != null) await settings.setThemeMode(picked);
  }

  Future<void> _toggleNotifications(BuildContext context,
      SettingsController settings, bool turnOn) async {
    final notifications = context.read<NotificationService>();
    final messenger = ScaffoldMessenger.of(context);

    if (!turnOn) {
      await settings.setNotificationsOn(false);
      return;
    }

    final go = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Allow reminders?'),
        content: const Text(
          'Reminders are scheduled on this phone and work offline. They tell '
          'you when a service is due or a document is about to expire. '
          'Android will ask for permission next.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Not now'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    if (go != true) return;

    final allowed = await notifications.requestPermission();
    if (!allowed) {
      messenger.showSnackBar(const SnackBar(
        content: Text(
            'Permission was not given. You can allow notifications for this '
            'app in Android settings.'),
      ));
      return;
    }
    await settings.setNotificationsOn(true);
  }

  Future<void> _sendTest(BuildContext context) async {
    final notifications = context.read<NotificationService>();
    final messenger = ScaffoldMessenger.of(context);
    if (!await notifications.hasPermission()) {
      messenger.showSnackBar(const SnackBar(
        content: Text('Notifications are not allowed yet. Turn them on first.'),
      ));
      return;
    }
    final ok = await notifications.showTest();
    messenger.showSnackBar(SnackBar(
      content: Text(ok
          ? 'Test notification sent.'
          : 'Could not show a notification on this phone.'),
    ));
  }

  Future<void> _logout(BuildContext context) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Log out?',
      message: 'You will need to log in again to see your data.',
      confirmLabel: 'Log out',
    );
    if (!ok) return;
    if (context.mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    // The app returns to the login screen by itself.
    await AuthService().signOut();
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final active = context.watch<VehicleController>().active;
    // Distance does not apply to a bicycle, so its setting is hidden.
    final showDistance = active == null || active.usesOdometer;
    final username = AuthService().username;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.account_circle_outlined),
            title: const Text('Account'),
            subtitle: Text(username.isEmpty ? 'Signed in' : username),
          ),
          const ListTile(
            leading: Icon(Icons.payments_outlined),
            title: Text('Currency'),
            subtitle: Text('Peso (₱)'),
          ),
          const Divider(),
          if (showDistance)
            ListTile(
              leading: const Icon(Icons.speed),
              title: const Text('Due-soon distance'),
              subtitle: Text('${settings.soonKm} km before it is due'),
              onTap: () async {
                final v = await _pickNumber(
                  context,
                  title: 'Due-soon distance',
                  choices: SettingsController.soonKmChoices,
                  current: settings.soonKm,
                  unit: 'km',
                );
                if (v != null) await settings.setSoonKm(v);
              },
            ),
          ListTile(
            leading: const Icon(Icons.event_available_outlined),
            title: const Text('Due-soon time'),
            subtitle: Text('${settings.soonDays} days before it is due'),
            onTap: () async {
              final v = await _pickNumber(
                context,
                title: 'Due-soon time',
                choices: SettingsController.soonDaysChoices,
                current: settings.soonDays,
                unit: 'days',
              );
              if (v != null) await settings.setSoonDays(v);
            },
          ),
          ListTile(
            leading: const Icon(Icons.schedule),
            title: const Text('Reminder time'),
            subtitle: Text(settings.reminderTime.format(context)),
            onTap: () async {
              final t = await showTimePicker(
                context: context,
                initialTime: settings.reminderTime,
              );
              if (t != null) await settings.setReminderTime(t);
            },
          ),
          ListTile(
            leading: const Icon(Icons.brightness_6_outlined),
            title: const Text('Theme'),
            subtitle: Text(SettingsController.themeLabel(settings.themeMode)),
            onTap: () => _pickTheme(context, settings),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.list_alt),
            title: const Text('Dropdown lists'),
            subtitle: const Text('Add, edit or delete choices'),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const ChoiceListsScreen()),
            ),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.notifications_active_outlined),
            title: const Text('Notifications'),
            subtitle: Text(settings.notificationsOn
                ? 'On. Reminders are shown at ${settings.reminderTime.format(context)}.'
                : 'Off'),
            value: settings.notificationsOn,
            onChanged: (v) => _toggleNotifications(context, settings, v),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: OutlinedButton.icon(
              onPressed: () => _sendTest(context),
              icon: const Icon(Icons.notifications_none),
              label: const Text('Send test notification'),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Text(
              'Notifications are refreshed for the vehicle you have open.',
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ),
          const Divider(),
          ListTile(
            leading: Icon(Icons.logout, color: theme.colorScheme.error),
            title: Text('Log out',
                style: TextStyle(color: theme.colorScheme.error)),
            onTap: () => _logout(context),
          ),
        ],
      ),
    );
  }
}
