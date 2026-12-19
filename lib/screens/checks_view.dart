import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../controllers/check_controller.dart';
import '../controllers/vehicle_controller.dart';
import '../logic/checklists.dart';
import '../models/check_session.dart';
import '../models/vehicle.dart';
import '../utils/app_constants.dart';
import '../utils/formatters.dart';
import '../widgets/empty_state.dart';
import '../widgets/paged_list.dart';
import '../widgets/tire_loader.dart';
import 'check_detail_screen.dart';
import 'check_run_screen.dart';
import 'checklist_editor_screen.dart';

/// A full screen with the checks, opened from the Home tab.
class ChecksScreen extends StatelessWidget {
  const ChecksScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pre-trip checks')),
      body: const ChecksView(),
    );
  }
}

/// VIEW (READ): the Checks tab. Choose a checklist, see open problems and
/// the history of past checks.
class ChecksView extends StatelessWidget {
  const ChecksView({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<CheckController>();
    final vehicle = context.watch<VehicleController>().active;
    final theme = Theme.of(context);

    if (vehicle == null) {
      return const EmptyState(
        icon: Icons.fact_check_outlined,
        title: 'Add a vehicle first',
        message: 'Checks are saved to a vehicle.',
      );
    }
    if (controller.isLoading) {
      return const Center(child: TireLoader());
    }
    if (controller.error != null) {
      return EmptyState(
        icon: Icons.cloud_off,
        title: 'Something went wrong',
        message: controller.error!,
        actionLabel: 'Try again',
        onAction: controller.retry,
      );
    }

    final checklists = Checklists.forVehicle(vehicle);
    final isOther = vehicle.type == AppConstants.typeOther;
    final problems = controller.openProblems;
    final sessions = controller.sessions;

    // First time: nothing has been checked yet, so show one clear screen and
    // let the user choose which checklist to start, instead of three cards.
    if (isOther && checklists.isEmpty && sessions.isEmpty) {
      return EmptyState(
        icon: Icons.checklist,
        title: 'Make your own checklist',
        message: 'Choose what to check on ${vehicle.vehicName}.',
        actionLabel: 'Set up checklist',
        onAction: () => openChecklistEditor(context, vehicle),
      );
    }

    if (!isOther && sessions.isEmpty && problems.isEmpty) {
      return EmptyState(
        icon: Icons.assignment_turned_in,
        title: 'Start your first pre-trip check',
        message: checklists.length == 1
            ? 'Run ${checklists.first.name} and walk around the vehicle.'
            : 'Choose the checklist you want to use. You can add more later.',
        actionLabel:
            checklists.length == 1 ? 'Start check' : 'Choose checklist',
        onAction: () => checklists.length == 1
            ? openCheckRun(context, vehicle, checklists.first)
            : _chooseChecklist(context, vehicle, checklists),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Choose a checklist', style: theme.textTheme.labelLarge),
        const SizedBox(height: 8),
        for (final list in checklists)
          _ChecklistCard(
            checklist: list,
            last: controller.lastSessionOf(list.name),
            onTap: () => openCheckRun(context, vehicle, list),
          ),
        if (isOther)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => openChecklistEditor(context, vehicle),
              icon: const Icon(Icons.edit_outlined),
              label: Text(checklists.isEmpty
                  ? 'Set up checklist'
                  : 'Edit checklist'),
            ),
          ),
        if (!isOther && Checklists.forVehicleType(vehicle.type).length > 1)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => _manageChecklists(context, vehicle),
              icon: const Icon(Icons.tune),
              label: const Text('Add or remove checklists'),
            ),
          ),
        const SizedBox(height: 16),
        Text('Open problems', style: theme.textTheme.labelLarge),
        const SizedBox(height: 8),
        if (problems.isEmpty)
          const Card(
            child: ListTile(
              leading: Icon(Icons.check_circle_outline),
              title: Text('No open problems'),
            ),
          )
        else
          for (final p in problems)
            Card(
              child: ListTile(
                leading: Icon(Icons.error, color: theme.colorScheme.error),
                title: Text(p.item.label),
                subtitle: Text(
                    '${p.item.note.isEmpty ? 'Problem' : p.item.note} · '
                    '${p.session.checklist}, ${Formatters.date(p.session.date)}'),
                trailing: OutlinedButton(
                  onPressed: () async {
                    final result = await context
                        .read<CheckController>()
                        .markFixed(p.session, p.index);
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(result.message)));
                  },
                  child: const Text('Mark fixed'),
                ),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) =>
                        CheckDetailScreen(sessionId: p.session.id!),
                  ),
                ),
              ),
            ),
        const SizedBox(height: 16),
        Text('Past checks', style: theme.textTheme.labelLarge),
        const SizedBox(height: 8),
        if (sessions.isEmpty)
          const Card(
            child: ListTile(
              leading: Icon(Icons.history),
              title: Text('No checks yet'),
              subtitle: Text('Pick a checklist above to run your first one.'),
            ),
          )
        else
          PagedList(
            total: sessions.length,
            builder: (context, visible, footer) => Column(
              children: [
                for (final s in sessions.take(visible))
                Card(
                  child: ListTile(
                    title: Text('${s.checklist} · ${Formatters.date(s.date)}'),
                    subtitle: Text('${s.checkedCount} of ${s.items.length} checked'),
                    trailing: _ResultChip(session: s),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => CheckDetailScreen(sessionId: s.id!),
                      ),
                    ),
                  ),
                ),
                ?footer,
              ],
            ),
          ),
      ],
    );
  }
}

/// Bottom sheet that lets the user pick one checklist, then starts the check.
Future<void> _chooseChecklist(
    BuildContext context, Vehicle vehicle, List<Checklist> checklists) async {
  final picked = await showModalBottomSheet<Checklist>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text('Choose a checklist',
                style: Theme.of(sheetContext).textTheme.titleMedium),
          ),
          for (final list in checklists)
            ListTile(
              title: Text(list.name),
              subtitle: Text(list.tagline),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(sheetContext).pop(list),
            ),
        ],
      ),
    ),
  );
  if (picked == null || !context.mounted) return;
  // The first pick becomes this vehicle's only checklist. Not awaited, so the
  // check opens at once, even on a slow connection.
  context.read<VehicleController>().updateChecklists(vehicle, [picked.name]);
  openCheckRun(context, vehicle, picked);
}

/// Lets the owner tick the checklists to keep. At least one stays ticked.
Future<void> _manageChecklists(BuildContext context, Vehicle vehicle) async {
  final all = Checklists.forVehicleType(vehicle.type);
  final chosen = {for (final c in Checklists.forVehicle(vehicle)) c.name};
  final saved = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (dialogContext, setState) => AlertDialog(
        title: const Text('Your checklists'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final list in all)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(list.name),
                  subtitle: Text(list.tagline),
                  value: chosen.contains(list.name),
                  onChanged: (v) => setState(() => v == true
                      ? chosen.add(list.name)
                      : chosen.remove(list.name)),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: chosen.isEmpty
                ? null
                : () => Navigator.of(dialogContext).pop(true),
            child: const Text('Save'),
          ),
        ],
      ),
    ),
  );
  if (saved != true || !context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  final result =
      await context.read<VehicleController>().updateChecklists(vehicle, [
    for (final list in all)
      if (chosen.contains(list.name)) list.name,
  ]);
  messenger.showSnackBar(SnackBar(content: Text(result.message)));
}

class _ChecklistCard extends StatelessWidget {
  const _ChecklistCard(
      {required this.checklist, required this.last, required this.onTap});

  final Checklist checklist;
  final CheckSession? last;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(checklist.name,
                            style: theme.textTheme.titleMedium),
                        Text(
                          checklist.tagline,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right),
                ],
              ),
              const SizedBox(height: 6),
              if (checklist.items.length >= 8 &&
                  checklist.name != Checklists.customName)
                // A long checklist shows its letters, colored by the last check.
                Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: [
                    for (var i = 0; i < checklist.items.length; i++)
                      _Letter(
                        code: checklist.items[i].code,
                        status: (last != null && i < last!.items.length)
                            ? last!.items[i].status
                            : CheckStatus.unchecked,
                        fixed: (last != null && i < last!.items.length)
                            ? last!.items[i].fixed
                            : false,
                      ),
                  ],
                )
              else
                Text(checklist.description, style: theme.textTheme.bodySmall),
              if (last != null) ...[
                const SizedBox(height: 6),
                Text('Last check: ${Formatters.date(last!.date)}',
                    style: theme.textTheme.bodySmall),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Letter extends StatelessWidget {
  const _Letter(
      {required this.code, required this.status, required this.fixed});

  final String code;
  final CheckStatus status;
  final bool fixed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Color background;
    switch (status) {
      case CheckStatus.ok:
        background = Colors.green.shade200;
      case CheckStatus.problem:
        background = fixed ? Colors.green.shade200 : Colors.red.shade200;
      case CheckStatus.unchecked:
        background = theme.colorScheme.surfaceContainerHighest;
    }
    return Container(
      width: 26,
      height: 26,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        code,
        style: const TextStyle(
            fontWeight: FontWeight.w600, fontSize: 13, color: Colors.black87),
      ),
    );
  }
}

class _ResultChip extends StatelessWidget {
  const _ResultChip({required this.session});

  final CheckSession session;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (session.problemCount == 0) {
      return const Chip(label: Text('✓ All OK'));
    }
    if (session.openProblemCount == 0) {
      return const Chip(label: Text('✓ Fixed'));
    }
    return Chip(
      label: Text('${session.openProblemCount} open'),
      backgroundColor: theme.colorScheme.errorContainer,
    );
  }
}