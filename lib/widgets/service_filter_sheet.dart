import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../controllers/service_controller.dart';
import '../logic/service_filter.dart';
import '../utils/formatters.dart';

/// Bottom sheet to filter the Services list by name and by dates.
Future<void> showServiceFilterSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => ChangeNotifierProvider<ServiceController>.value(
      value: context.read<ServiceController>(),
      child: const _ServiceFilterSheet(),
    ),
  );
}

class _ServiceFilterSheet extends StatefulWidget {
  const _ServiceFilterSheet();

  @override
  State<_ServiceFilterSheet> createState() => _ServiceFilterSheetState();
}

class _ServiceFilterSheetState extends State<_ServiceFilterSheet> {
  String? _name;
  DateTime? _from;
  DateTime? _to;

  @override
  void initState() {
    super.initState();
    final current = context.read<ServiceController>().filter;
    _name = current.serviceName;
    _from = current.from;
    _to = current.to;
  }

  Future<void> _pick({required bool isFrom}) async {
    final now = DateTime.now();
    final initial = (isFrom ? _from : _to) ?? now;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 1, 12, 31),
    );
    if (picked == null) return;
    setState(() {
      if (isFrom) {
        _from = picked;
        if (_to != null && _to!.isBefore(picked)) _to = picked;
      } else {
        _to = picked;
        if (_from != null && _from!.isAfter(picked)) _from = picked;
      }
    });
  }

  void _apply() {
    context.read<ServiceController>().setFilter(
          ServiceFilter(serviceName: _name, from: _from, to: _to),
        );
    Navigator.of(context).pop();
  }

  void _clear() {
    context.read<ServiceController>().clearFilter();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final names = context.watch<ServiceController>().topServiceNames;
    final theme = Theme.of(context);

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
            16, 16, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Filter services', style: theme.textTheme.titleMedium),
              const SizedBox(height: 12),
              Text('Type', style: theme.textTheme.labelLarge),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  ChoiceChip(
                    label: const Text('All'),
                    selected: _name == null,
                    onSelected: (_) => setState(() => _name = null),
                  ),
                  for (final name in names)
                    ChoiceChip(
                      label: Text(name),
                      selected: _name?.toLowerCase() == name.toLowerCase(),
                      onSelected: (_) => setState(() => _name = name),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _DateField(
                      label: 'From',
                      value: _from,
                      onTap: () => _pick(isFrom: true),
                      onClear: () => setState(() => _from = null),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _DateField(
                      label: 'To',
                      value: _to,
                      onTap: () => _pick(isFrom: false),
                      onClear: () => setState(() => _to = null),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                        onPressed: _clear, child: const Text('Clear')),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                        onPressed: _apply, child: const Text('Apply')),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DateField extends StatelessWidget {
  const _DateField({
    required this.label,
    required this.value,
    required this.onTap,
    required this.onClear,
  });

  final String label;
  final DateTime? value;
  final VoidCallback onTap;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          isDense: true,
          suffixIcon: value == null
              ? const Icon(Icons.calendar_today, size: 18)
              : IconButton(
                  tooltip: 'Clear $label',
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: onClear,
                ),
        ),
        child: Text(value == null ? 'Any' : Formatters.date(value!)),
      ),
    );
  }
}
