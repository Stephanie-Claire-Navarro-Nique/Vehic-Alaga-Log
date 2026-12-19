import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../controllers/vehicle_controller.dart';
import '../logic/checklists.dart';
import '../models/vehicle.dart';

void openChecklistEditor(BuildContext context, Vehicle vehicle) {
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => ChecklistEditorScreen(vehicle: vehicle),
    ),
  );
}

/// VIEW (UPDATE): the owner of an "Other" vehicle chooses what gets checked.
class ChecklistEditorScreen extends StatefulWidget {
  const ChecklistEditorScreen({super.key, required this.vehicle});

  final Vehicle vehicle;

  @override
  State<ChecklistEditorScreen> createState() => _ChecklistEditorScreenState();
}

class _ChecklistEditorScreenState extends State<ChecklistEditorScreen> {
  late final List<String> _items = [...?widget.vehicle.checkItems];
  bool _saving = false;

  bool _has(String label, {int? except}) {
    for (var i = 0; i < _items.length; i++) {
      if (i != except && _items[i].toLowerCase() == label.toLowerCase()) {
        return true;
      }
    }
    return false;
  }

  /// Adds a new item, or renames the one at [index].
  Future<void> _type({int? index}) async {
    var text = index == null ? '' : _items[index];
    final label = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(index == null ? 'Add item' : 'Edit item'),
        content: TextFormField(
          initialValue: text,
          autofocus: true,
          maxLength: 30,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(hintText: 'Example: Horn'),
          onChanged: (v) => text = v,
          onFieldSubmitted: (v) => Navigator.of(ctx).pop(v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(text),
            child: const Text('OK'),
          ),
        ],
      ),
    );
    final clean = label?.trim() ?? '';
    if (clean.isEmpty || !mounted) return;
    if (_has(clean, except: index)) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('"$clean" is already in the list.')));
      return;
    }
    setState(() {
      if (index == null) {
        _items.add(clean);
      } else {
        _items[index] = clean;
      }
    });
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final result = await context
        .read<VehicleController>()
        .updateCheckItems(widget.vehicle, _items);
    if (!mounted) return;
    setState(() => _saving = false);
    messenger.showSnackBar(SnackBar(content: Text(result.message)));
    if (result.success) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final suggestions =
        Checklists.suggestions.where((s) => !_has(s)).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Edit checklist')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Tap to add what applies to ${widget.vehicle.vehicName}',
              style: theme.textTheme.labelLarge),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final s in suggestions)
                ActionChip(
                  avatar: const Icon(Icons.add, size: 18),
                  label: Text(s),
                  onPressed:
                      _saving ? null : () => setState(() => _items.add(s)),
                ),
              ActionChip(
                avatar: const Icon(Icons.edit, size: 18),
                label: const Text('Type your own'),
                onPressed: _saving ? null : _type,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text('Your checklist (${_items.length})',
              style: theme.textTheme.labelLarge),
          const SizedBox(height: 8),
          if (_items.isEmpty) const Text('Nothing added yet.'),
          for (var i = 0; i < _items.length; i++)
            Card(
              child: ListTile(
                title: Text(_items[i]),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.edit_outlined),
                      tooltip: 'Edit',
                      onPressed: _saving ? null : () => _type(index: i),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline),
                      tooltip: 'Delete',
                      onPressed: _saving
                          ? null
                          : () => setState(() => _items.removeAt(i)),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: const Text('Save checklist'),
          ),
        ],
      ),
    );
  }
}
