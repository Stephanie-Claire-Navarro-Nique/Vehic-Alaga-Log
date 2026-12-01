import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../controllers/vehicle_controller.dart';
import '../models/vehicle.dart';
import '../utils/formatters.dart';
import '../utils/odometer_validator.dart';
import '../utils/validators.dart';
import 'confirm_dialog.dart';
import 'odometer_reset_dialog.dart';

/// Quick sheet to type the current odometer reading.
Future<void> showOdometerSheet(BuildContext context, Vehicle vehicle) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
      child: _OdometerSheet(vehicle: vehicle),
    ),
  );
}

class _OdometerSheet extends StatefulWidget {
  const _OdometerSheet({required this.vehicle});

  final Vehicle vehicle;

  @override
  State<_OdometerSheet> createState() => _OdometerSheetState();
}

class _OdometerSheetState extends State<_OdometerSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _controller;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _controller =
        TextEditingController(text: widget.vehicle.odometer.toString());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _error = null);
    if (!_formKey.currentState!.validate()) return;

    final vehicle = widget.vehicle;
    final km = int.parse(_controller.text.trim().replaceAll(',', ''));
    final check =
        OdometerValidator.check(newReading: km, current: vehicle.odometer);

    if (check == OdometerCheck.tooLow) {
      setState(() => _error =
          'Lower than your last reading (${Formatters.km(vehicle.odometer)}). '
          'Check the number and try again.');
      return;
    }

    if (check == OdometerCheck.bigJump) {
      final ok = await showConfirmDialog(
        context,
        title: 'Big jump. Is this right?',
        message: 'This is ${Formatters.km(km - vehicle.odometer)} more than '
            'your last reading of ${Formatters.km(vehicle.odometer)}. '
            'A typed extra digit is easy to miss.',
        confirmLabel: 'Yes, save',
      );
      if (!ok || !mounted) return;
    }

    final controller = context.read<VehicleController>();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);

    setState(() => _saving = true);
    final result = await controller.updateOdometer(vehicle, km);
    if (!mounted) return;
    setState(() => _saving = false);

    messenger.showSnackBar(SnackBar(content: Text(result.message)));
    if (result.success) navigator.pop();
  }

  Future<void> _reset() async {
    final navigator = Navigator.of(context);
    final saved = await showOdometerResetDialog(context, widget.vehicle);
    if (saved && mounted) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final vehicle = widget.vehicle;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Update odometer',
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 4),
              Text('Last reading ${Formatters.km(vehicle.odometer)}'),
              const SizedBox(height: 16),
              TextFormField(
                controller: _controller,
                autofocus: true,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Odometer (km)',
                  errorText: _error,
                  border: const OutlineInputBorder(),
                ),
                validator: Validators.requiredOdometer,
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Save'),
                ),
              ),
              const SizedBox(height: 4),
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  onPressed: _saving ? null : _reset,
                  child: const Text('Odometer replaced? Reset'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
