import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../controllers/check_controller.dart';
import '../models/check_session.dart';
import '../utils/formatters.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/empty_state.dart';
import '../widgets/network_photo.dart';

/// VIEW (READ and UPDATE): one saved check. A problem can be marked fixed.
class CheckDetailScreen extends StatelessWidget {
  const CheckDetailScreen({super.key, required this.sessionId});

  final String sessionId;

  Future<void> _delete(BuildContext context, CheckSession session) async {
    final controller = context.read<CheckController>();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete this check?',
      message: '${session.checklist} on ${Formatters.date(session.date)} '
          'will be removed. This cannot be undone.',
    );
    if (!confirmed) return;
    final result = await controller.delete(sessionId);
    messenger.showSnackBar(SnackBar(content: Text(result.message)));
    if (result.success) navigator.pop();
  }

  Future<void> _fix(BuildContext context, CheckSession session, int i) async {
    final result =
        await context.read<CheckController>().markFixed(session, i);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(result.message)));
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<CheckController>().byId(sessionId);
    if (session == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Check')),
        body: const EmptyState(
          icon: Icons.fact_check_outlined,
          title: 'This check no longer exists',
          message: 'It may have been deleted.',
        ),
      );
    }

    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(session.checklist),
        actions: [
          IconButton(
            tooltip: 'Delete',
            icon: const Icon(Icons.delete_outline),
            onPressed: () => _delete(context, session),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(Formatters.date(session.date),
              style: theme.textTheme.titleMedium),
          const SizedBox(height: 12),
          for (var i = 0; i < session.items.length; i++)
            _ItemRow(
              item: session.items[i],
              onFix: () => _fix(context, session, i),
            ),
        ],
      ),
    );
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({required this.item, required this.onFix});

  final CheckItem item;
  final VoidCallback onFix;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    late final IconData icon;
    Color? color;
    switch (item.status) {
      case CheckStatus.ok:
        icon = Icons.check_circle;
        color = Colors.green;
      case CheckStatus.problem:
        icon = item.fixed ? Icons.build_circle : Icons.error;
        color = item.fixed ? Colors.green : theme.colorScheme.error;
      case CheckStatus.unchecked:
        icon = Icons.remove_circle_outline;
        color = theme.colorScheme.outline;
    }

    return Card(
      child: ListTile(
        leading: Icon(icon, color: color),
        title: Text('${item.code} · ${item.label}'),
        subtitle: item.status == CheckStatus.problem
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.note.isEmpty ? 'Problem' : item.note),
                  if (item.hasImage) ...[
                    const SizedBox(height: 8),
                    NetworkPhoto(
                      url: item.imageUrl!,
                      height: 160,
                      width: double.infinity,
                    ),
                  ],
                ],
              )
            : Text(item.status == CheckStatus.ok ? 'OK' : 'Not checked'),
        trailing: item.isOpenProblem
            ? OutlinedButton(onPressed: onFix, child: const Text('Mark fixed'))
            : (item.status == CheckStatus.problem
                ? const Chip(label: Text('Fixed'))
                : null),
      ),
    );
  }
}
