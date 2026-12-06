import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../controllers/vehicle_controller.dart';
import '../models/vehicle.dart';
import '../utils/app_constants.dart';
import '../utils/validators.dart';

void openVehicleForm(BuildContext context, [Vehicle? existing]) {
  Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => VehicleFormScreen(existing: existing)),
  );
}

/// VIEW (CREATE and UPDATE): add or edit a vehicle.
class VehicleFormScreen extends StatefulWidget {
  const VehicleFormScreen({super.key, this.existing});

  final Vehicle? existing;

  @override
  State<VehicleFormScreen> createState() => _VehicleFormScreenState();
}

class _VehicleFormScreenState extends State<VehicleFormScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _vehicName;
  late final TextEditingController _make;
  late final TextEditingController _model;
  late final TextEditingController _year;
  late final TextEditingController _plate;
  late final TextEditingController _odometer;
  late String _type;
  bool _saving = false;

  bool get _isEdit => widget.existing != null;
  bool get _usesOdometer => _type != AppConstants.typeBicycle;

  @override
  void initState() {
    super.initState();
    final v = widget.existing;
    _type = v?.type ?? AppConstants.typeMotorcycle;
    _vehicName = TextEditingController(text: v?.vehicName ?? '');
    _make = TextEditingController(text: v?.make ?? '');
    _model = TextEditingController(text: v?.model ?? '');
    _year = TextEditingController(text: v?.year?.toString() ?? '');
    _plate = TextEditingController(text: v?.plate ?? '');
    _odometer = TextEditingController(text: v?.odometer.toString() ?? '0');
  }

  @override
  void dispose() {
    _vehicName.dispose();
    _make.dispose();
    _model.dispose();
    _year.dispose();
    _plate.dispose();
    _odometer.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    final yearText = _year.text.trim();
    final odometerText = _odometer.text.trim().replaceAll(',', '');
    final vehicle = Vehicle(
      id: widget.existing?.id,
      type: _type,
      vehicName: _vehicName.text.trim(),
      make: _make.text.trim(),
      model: _model.text.trim(),
      year: yearText.isEmpty ? null : int.parse(yearText),
      plate: _plate.text.trim(),
      odometer: (!_usesOdometer || odometerText.isEmpty)
          ? 0
          : int.parse(odometerText),
      isArchived: widget.existing?.isArchived ?? false,
    );

    final controller = context.read<VehicleController>();
    final result = _isEdit
        ? await controller.update(vehicle)
        : await controller.create(vehicle);

    if (!mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(result.message)));
    if (result.success) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? 'Edit vehicle' : 'Add vehicle')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('Type', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final type in AppConstants.vehicleTypes)
                  ChoiceChip(
                    label: Text(type),
                    selected: _type == type,
                    onSelected: (_) => setState(() => _type = type),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _vehicName,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Vehicle name *',
                hintText: 'Example: Click 150',
                border: OutlineInputBorder(),
              ),
              validator: (v) => Validators.required(v, field: 'Vehicle name'),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _make,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Make',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) =>
                        Validators.optionalText(v, field: 'Make', max: 40),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _model,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Model',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) =>
                        Validators.optionalText(v, field: 'Model', max: 40),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _year,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Year',
                      border: OutlineInputBorder(),
                    ),
                    validator: Validators.optionalYear,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _plate,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(
                      labelText: 'Plate',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) =>
                        Validators.optionalText(v, field: 'Plate', max: 15),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (_usesOdometer)
              TextFormField(
                controller: _odometer,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Odometer (km)',
                  border: OutlineInputBorder(),
                ),
                validator: Validators.requiredOdometer,
              )
            else
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(12),
                  child: Text(
                    'Distance fields are hidden for bicycles. '
                    'Reminders use time only.',
                  ),
                ),
              ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _saving ? null : _submit,
              child: _saving
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}
