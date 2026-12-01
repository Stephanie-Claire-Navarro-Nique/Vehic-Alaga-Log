import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../controllers/vehicle_controller.dart';
import '../models/vehicle.dart';
import '../utils/validators.dart';

/// Dialog for when the dashboard was replaced or rolled over.
/// Returns true when the reset was saved.
Future<bool> showOdometerResetDialog(BuildContext context, Vehicle vehicle) async {
  final saved = await showDialog<bool>(
    context: context,
    builder: (_) => _OdometerResetDialog(vehicle: vehicle),
  );
  return saved ?? false;
}

class _OdometerResetDialog extends StatefulWidget {
  const _OdometerResetDialog({required this.vehicle});

  final Vehicle vehicle;

  @override
  State<_OdometerResetDialog> createState() => _OdometerResetDialogState();
}

class _OdometerResetDialogState extends State<_OdometerResetDialog> {
  final _formKey = GlobalKey<FormState>();
  final _reading = TextEditingController(text: '0');
  final _note = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _reading.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final controller = context.read<VehicleController>();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final km = int.parse(_reading.text.trim().replaceAll(',', ''));

    setState(() => _saving = true);
    final result = await controller.resetOdometer(
      widget.vehicle,
      km,
      _note.text,
    );
    if (!mounted) return;
    setState(() => _saving = false);

    messenger.showSnackBar(SnackBar(content: Text(result.message)));
    if (result.success) navigator.pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Reset odometer'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Use this when the dashboard was replaced or rolled over. '
                'The new number becomes the baseline, and a note is kept.',
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _reading,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'New reading (km)',
                  border: OutlineInputBorder(),
                ),
                validator: Validators.requiredOdometer,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _note,
                maxLength: 100,
                decoration: const InputDecoration(
                  labelText: 'Note',
                  hintText: 'Replaced instrument cluster',
                  border: OutlineInputBorder(),
                ),
                validator: (v) =>
                    Validators.optionalText(v, field: 'Note', max: 100),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: const Text('Save reset'),
        ),
      ],
    );
  }
}
