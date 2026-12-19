import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../services/account_deletion_service.dart';
import '../services/auth_service.dart';
import '../services/notification_service.dart';
import '../services/pending_photo_service.dart';
import '../utils/app_exception.dart';
import 'tire_loader.dart';
import 'type_to_confirm_dialog.dart';

/// "Delete account" in the More tab.
class DeleteAccountTile extends StatelessWidget {
  const DeleteAccountTile({super.key});

  Future<String?> _askPassword(BuildContext context) {
    var text = '';
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Enter your password'),
        content: TextField(
          obscureText: true,
          autofocus: true,
          onChanged: (v) => text = v,
          decoration: const InputDecoration(labelText: 'Password'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(text),
            child: const Text('Delete account'),
          ),
        ],
      ),
    );
  }

  Future<void> _delete(BuildContext context) async {
    final auth = AuthService();
    final messenger = ScaffoldMessenger.of(context);
    final notifications = context.read<NotificationService>();
    final pending = context.read<PendingPhotoService>();

    final ok = await showTypeToConfirmDialog(
      context,
      title: 'Delete your account?',
      message: 'Your vehicles, records, documents and account will be removed. '
          'This cannot be undone. Make a backup first if you want a copy.',
      confirmText: 'DELETE',
    );
    if (!ok || !context.mounted) return;

    String? password;
    if (auth.hasPassword) {
      password = await _askPassword(context);
      if (password == null || password.isEmpty) return;
    }
    if (!context.mounted) return;

    final navigator = Navigator.of(context, rootNavigator: true);
    var waiting = false;
    try {
      if (!await auth.confirmIdentity(password)) return;
      if (!context.mounted) return;
      waiting = true;
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => const PopScope(
          canPop: false,
          child: Center(child: TireLoader()),
        ),
      );
      await AccountDeletionService().deleteAll();
      // Photos still waiting for the internet belong to the deleted account.
      await pending.clear();
      // The app returns to the login screen by itself.
      await notifications.cancelAll();
    } on AppException catch (e) {
      if (waiting && navigator.mounted) navigator.pop();
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.error;
    return ListTile(
      leading: Icon(Icons.delete_forever_outlined, color: color),
      title: Text('Delete account', style: TextStyle(color: color)),
      onTap: () => _delete(context),
    );
  }
}
