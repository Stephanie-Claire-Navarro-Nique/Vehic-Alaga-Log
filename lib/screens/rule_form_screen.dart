import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../controllers/reminder_controller.dart';
import '../models/reminder_rule.dart';
import '../models/vehicle.dart';
import '../utils/validators.dart';
import '../widgets/confirm_dialog.dart';

void openRuleForm(BuildContext context, Vehicle vehicle,
    [ReminderRule? existing]) {
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => RuleFormScreen(vehicle: vehicle, existing: existing),
    ),
  );
}

/// VIEW: add or edit a reminder rule.
class RuleFormScreen extends StatefulWidget {
  const RuleFormScreen({super.key, required this.vehicle, this.existing});

  final Vehicle vehicle;
  final ReminderRule? existing;

  @override
  State<RuleFormScreen> createState() => _RuleFormScreenState();
}

class _RuleFormScreenState extends State<RuleFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _km;
  late final TextEditingController _months;
  late bool _enabled;
  String? _intervalError;
  bool _saving = false;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final r = widget.existing;
    _name = TextEditingController(text: r?.serviceName ?? '');
    _km = TextEditingController(text: r?.intervalKm?.toString() ?? '');
    _months = TextEditingController(text: r?.intervalMonths?.toString() ?? '');
    _enabled = r?.enabled ?? true;
  }

  @override
  void dispose() {
    _name.dispose();
    _km.dispose();
    _months.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _intervalError = null);
    if (!_formKey.currentState!.validate()) return;

    final km = widget.vehicle.usesOdometer && _km.text.trim().isNotEmpty
        ? int.parse(_km.text.trim().replaceAll(',', ''))
        : null;
    final months =
        _months.text.trim().isEmpty ? null : int.parse(_months.text.trim());

    if (km == null && months == null) {
      setState(() => _intervalError = widget.vehicle.usesOdometer
          ? 'Enter a distance interval, a time interval, or both.'
          : 'Enter a time interval in months.');
      return;
    }

    final controller = context.read<ReminderController>();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);

    final rule = ReminderRule(
      id: widget.existing?.id,
      vehicleId: widget.vehicle.id!,
      serviceName: _name.text.trim(),
      intervalKm: km,
      intervalMonths: months,
      enabled: _enabled,
    );

    setState(() => _saving = true);
    final result =
        _isEdit ? await controller.update(rule) : await controller.create(rule);
    if (!mounted) return;
    setState(() => _saving = false);
    messenger.showSnackBar(SnackBar(content: Text(result.message)));
    if (result.success) navigator.pop();
  }

  Future<void> _delete() async {
    final controller = context.read<ReminderController>();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showConfirmDialog(
      context,
      title: 'Delete this rule?',
      message: '${widget.existing!.serviceName} will no longer be tracked. '
          'Your service records are kept.',
    );
    if (!ok) return;
    final result = await controller.delete(widget.existing!.id!);
    messenger.showSnackBar(SnackBar(content: Text(result.message)));
    if (result.success) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final usesOdometer = widget.vehicle.usesOdometer;
    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? 'Edit rule' : 'Add rule')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Service name *',
                helperText: 'Must match the name used when logging a service.',
                border: OutlineInputBorder(),
              ),
              validator: (v) => Validators.required(v, field: 'Service name'),
            ),
            const SizedBox(height: 16),
            if (usesOdometer) ...[
              TextFormField(
                controller: _km,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Interval (km)',
                  border: OutlineInputBorder(),
                ),
                validator: (v) =>
                    Validators.optionalPositiveInt(v, field: 'Interval (km)'),
              ),
              const SizedBox(height: 16),
            ],
            TextFormField(
              controller: _months,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Interval (months)',
                helperText: usesOdometer
                    ? 'Leave one interval empty for a time-only or '
                        'distance-only rule.'
                    : 'Bicycles use time only.',
                errorText: _intervalError,
                border: const OutlineInputBorder(),
              ),
              validator: (v) => Validators.optionalPositiveInt(v,
                  field: 'Interval (months)', max: 240),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Enabled'),
              value: _enabled,
              onChanged: (v) => setState(() => _enabled = v),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Save'),
            ),
            if (_isEdit) ...[
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: _delete,
                child: const Text('Delete'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
