import 'package:material_ui/material_ui.dart';

import '../logic/choice_defaults.dart';
import '../logic/choice_rules.dart';
import '../services/choice_service.dart';
import 'confirm_dialog.dart';

/// A form field that opens a dropdown list the owner can add to, edit and
/// delete from. Each vehicle type ([scope]) has its own list.
class ChoiceField extends StatelessWidget {
  const ChoiceField({
    super.key,
    required this.controller,
    required this.label,
    required this.kind,
    required this.scope,
    this.validator,
    this.hidden = const {},
  });

  final TextEditingController controller;
  final String label;
  final String kind;
  final String scope;
  final String? Function(String?)? validator;
  final Set<String> hidden;

  Future<void> _open(BuildContext context) async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: SizedBox(
          height: MediaQuery.of(ctx).size.height * 0.6,
          child: ChoiceList(
            kind: kind,
            scope: scope,
            hidden: hidden,
            onPick: (value) => Navigator.of(ctx).pop(value),
          ),
        ),
      ),
    );
    if (picked != null) controller.text = picked;
  }

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      readOnly: true,
      onTap: () => _open(context),
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        errorMaxLines: 3,
        suffixIcon: const Icon(Icons.arrow_drop_down),
      ),
      validator: validator,
    );
  }
}

/// The list itself, with add, edit and delete.
class ChoiceList extends StatefulWidget {
  const ChoiceList({
    super.key,
    required this.kind,
    required this.scope,
    this.onPick,
    this.hidden = const {},
  });

  final String kind;
  final String scope;
  final ValueChanged<String>? onPick;
  final Set<String> hidden;

  @override
  State<ChoiceList> createState() => _ChoiceListState();
}

class _ChoiceListState extends State<ChoiceList> {
  final _service = ChoiceService();

  void _save(List<String> items) {
    // Not awaited: offline, the change is kept on the phone and sent later.
    _service.save(widget.kind, widget.scope, items).catchError((_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save the list.')));
    });
  }

  Future<String?> _ask(List<String> items, [String old = '']) async {
    var text = old;
    final value = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(old.isEmpty ? 'Add item' : 'Edit item'),
        content: TextFormField(
          initialValue: old,
          autofocus: true,
          maxLength: 40,
          textCapitalization: TextCapitalization.words,
          onChanged: (v) => text = v,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (value == null || value.isEmpty || value == old) return null;
    if (choiceTaken(items, value, old: old)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('That item is already in the list.')));
      }
      return null;
    }
    return value;
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<String>?>(
      stream: _service.watch(widget.kind, widget.scope),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(child: Text('Could not load the list.'));
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final items =
            snapshot.data ?? defaultChoices(widget.kind, widget.scope);
        return ListView(
          children: [
            ListTile(
              leading: const Icon(Icons.add),
              title: const Text('Add new'),
              onTap: () async {
                final value = await _ask(items);
                if (value == null) return;
                _save(addChoice(items, value));
                widget.onPick?.call(value);
              },
            ),
            const Divider(height: 1),
            if (items.isEmpty)
              const ListTile(title: Text('Nothing here yet. Add your first.')),
            for (final item in items.where((i) => !widget.hidden.contains(i)))
              ListTile(
                title: Text(item),
                onTap: widget.onPick == null
                    ? null
                    : () => widget.onPick!(item),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Edit',
                      icon: const Icon(Icons.edit_outlined),
                      onPressed: () async {
                        final value = await _ask(items, item);
                        if (value == null) return;
                        _save(editChoice(items, item, value));
                      },
                    ),
                    IconButton(
                      tooltip: 'Delete',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () async {
                        final ok = await showConfirmDialog(
                          context,
                          title: 'Delete "$item"?',
                          message: 'Saved records keep their text.',
                          confirmLabel: 'Delete',
                        );
                        if (ok) _save(deleteChoice(items, item));
                      },
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}
