import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../controllers/vehicle_controller.dart';
import '../logic/document_status.dart';
import '../models/vehicle.dart';
import '../utils/app_constants.dart';
import '../utils/validators.dart';
import '../widgets/car_loader.dart';
import '../widgets/choice_field.dart';
import '../widgets/date_pickers.dart';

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

  // "Other" type: the person picks which details apply to this vehicle.
  // A checked detail is shown and becomes required.
  bool _useMake = false;
  bool _useModel = false;
  bool _useYear = false;
  bool _usePlate = false;

  // "Other" type: which parts of the app apply to this vehicle.
  bool _trackDistance = false;
  bool _trackFuel = false;
  bool _trackDocuments = false;
  final Set<String> _papers = {};

  bool get _isEdit => widget.existing != null;
  bool get _usesOdometer => _isOther ? _trackDistance : !_isBicycle;

  /// Bicycles use "Brand" (optional) and have no plate. Motorcycle, Car and
  /// Other need make, model, year and plate to be filled in.
  bool get _isBicycle => _type == AppConstants.typeBicycle;
  bool get _isOther => _type == AppConstants.typeOther;
  bool get _detailsRequired => !_isBicycle;

  bool get _showMake => !_isOther || _useMake;
  bool get _showModel => !_isOther || _useModel;
  bool get _showYear => !_isOther || _useYear;
  bool get _showPlate => !_isBicycle && (!_isOther || _usePlate);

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
    _useMake = (v?.make ?? '').isNotEmpty;
    _useModel = (v?.model ?? '').isNotEmpty;
    _useYear = v?.year != null;
    _usePlate = (v?.plate ?? '').isNotEmpty;
    if (v != null && v.type == AppConstants.typeOther) {
      _trackDistance = v.usesOdometer;
      _trackFuel = v.usesFuel;
      _trackDocuments = v.usesDocuments;
      _papers.addAll(v.documentTypes);
    }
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
      make: _showMake ? _make.text.trim() : '',
      model: _showModel ? _model.text.trim() : '',
      year: (!_showYear || yearText.isEmpty) ? null : int.parse(yearText),
      plate: _showPlate ? _plate.text.trim() : '',
      odometer: (!_usesOdometer || odometerText.isEmpty)
          ? 0
          : int.parse(odometerText),
      isArchived: widget.existing?.isArchived ?? false,
      // Only "Other" is chosen by the owner; the rest follow their type.
      trackDistance: _isOther ? _trackDistance : null,
      trackFuel: _isOther ? _trackFuel : null,
      trackDocuments: _isOther ? _trackDocuments : null,
      trackedPapers: _isOther ? _papers.toList() : null,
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

  /// The detail fields that apply to the chosen type, two per row.
  List<Widget> _detailRows() {
    final req = _detailsRequired;
    // A bicycle's brand and model are optional, but its year is required.
    final yearReq = req || _isBicycle;
    final fields = <Widget>[
      if (_showMake)
        ChoiceField(
          key: ValueKey('make $_type'),
          controller: _make,
          label: _isBicycle ? 'Brand' : 'Make *',
          kind: 'make',
          scope: _type,
          validator: (v) {
            final field = _isBicycle ? 'Brand' : 'Make';
            return req
                ? Validators.required(v, field: field, max: 40)
                : Validators.optionalText(v, field: field, max: 40);
          },
        ),
      if (_showModel)
        ChoiceField(
          key: ValueKey('model $_type'),
          controller: _model,
          label: req ? 'Model *' : 'Model',
          kind: 'model',
          scope: _type,
          validator: (v) => req
              ? Validators.required(v, field: 'Model', max: 40)
              : Validators.optionalText(v, field: 'Model', max: 40),
        ),
      if (_showYear)
        TextFormField(
          controller: _year,
          readOnly: true,
          onTap: () => pickYear(context, _year),
          decoration: InputDecoration(
            labelText: yearReq ? 'Year *' : 'Year',
            errorMaxLines: 3,
            border: const OutlineInputBorder(),
            suffixIcon: const Icon(Icons.calendar_today),
          ),
          validator:
              yearReq ? Validators.requiredYear : Validators.optionalYear,
        ),
      if (_showPlate)
        TextFormField(
          controller: _plate,
          textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(
            labelText: 'Plate *',
            border: OutlineInputBorder(),
          ),
          validator: (v) => Validators.required(v, field: 'Plate', max: 15),
        ),
    ];

    final rows = <Widget>[];
    for (var i = 0; i < fields.length; i += 2) {
      rows.add(Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: fields[i]),
          const SizedBox(width: 12),
          Expanded(
            child: i + 1 < fields.length ? fields[i + 1] : const SizedBox(),
          ),
        ],
      ));
      rows.add(const SizedBox(height: 16));
    }
    return rows;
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
                    onSelected: (_) => setState(() {
                      if (_type == type) return;
                      _type = type;
                      _vehicName.clear();
                      _make.clear();
                      _model.clear();
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            ChoiceField(
              key: ValueKey('name $_type'),
              controller: _vehicName,
              label: 'Vehicle name *',
              kind: 'name',
              scope: _type,
              validator: (v) => Validators.required(v, field: 'Vehicle name'),
            ),
            const SizedBox(height: 16),
            if (_isOther) ...[
              Text(
                'Which details apply to this vehicle?',
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  FilterChip(
                    label: const Text('Make'),
                    selected: _useMake,
                    onSelected: (v) => setState(() => _useMake = v),
                  ),
                  FilterChip(
                    label: const Text('Model'),
                    selected: _useModel,
                    onSelected: (v) => setState(() => _useModel = v),
                  ),
                  FilterChip(
                    label: const Text('Year'),
                    selected: _useYear,
                    onSelected: (v) => setState(() => _useYear = v),
                  ),
                  FilterChip(
                    label: const Text('Plate'),
                    selected: _usePlate,
                    onSelected: (v) => setState(() => _usePlate = v),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Checked details will appear below and must be filled in.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 16),
              Text(
                'What do you want to track?',
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  FilterChip(
                    label: const Text('Distance (odometer)'),
                    selected: _trackDistance,
                    onSelected: (v) => setState(() => _trackDistance = v),
                  ),
                  FilterChip(
                    label: const Text('Fuel log'),
                    selected: _trackFuel,
                    onSelected: (v) => setState(() => _trackFuel = v),
                  ),
                  FilterChip(
                    label: const Text('Documents'),
                    selected: _trackDocuments,
                    onSelected: (v) => setState(() => _trackDocuments = v),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Unchecked parts are hidden for this vehicle.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              if (_trackDocuments) ...[
                const SizedBox(height: 16),
                Text(
                  'Which papers does it have?',
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final paper in DocumentTypes.forVehicles)
                      if (paper != DocumentTypes.other)
                        FilterChip(
                          label: Text(paper),
                          selected: _papers.contains(paper),
                          onSelected: (v) => setState(() =>
                              v ? _papers.add(paper) : _papers.remove(paper)),
                        ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Other papers can always be added.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
              const SizedBox(height: 16),
            ],
            ..._detailRows(),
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
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    _isBicycle
                        ? 'Distance fields are hidden for bicycles. '
                            'Reminders use time only.'
                        : 'Distance is turned off for this vehicle. '
                            'Reminders use time only.',
                  ),
                ),
              ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _saving ? null : _submit,
              child: _saving
                  ? const CarLoader()
                  : const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}
