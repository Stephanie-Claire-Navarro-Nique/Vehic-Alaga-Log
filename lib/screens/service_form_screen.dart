import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../controllers/reminder_controller.dart';
import '../controllers/service_controller.dart';
import '../controllers/vehicle_controller.dart';
import '../models/service_record.dart';
import '../models/vehicle.dart';
import '../services/cloudinary_service.dart';
import '../utils/app_constants.dart';
import '../utils/app_exception.dart';
import '../utils/formatters.dart';
import '../utils/odometer_validator.dart';
import '../utils/validators.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/network_photo.dart';

void openServiceForm(
  BuildContext context,
  Vehicle vehicle, {
  ServiceRecord? existing,
  String? serviceName,
}) {
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => ServiceFormScreen(
        vehicle: vehicle,
        existing: existing,
        initialServiceName: serviceName,
      ),
    ),
  );
}

/// VIEW (CREATE and UPDATE): one form used for adding and editing a service.
class ServiceFormScreen extends StatefulWidget {
  const ServiceFormScreen({
    super.key,
    required this.vehicle,
    this.existing,
    this.initialServiceName,
  });

  final Vehicle vehicle;
  final ServiceRecord? existing; // null = add, not null = edit
  final String? initialServiceName; // set by the Log service shortcut

  @override
  State<ServiceFormScreen> createState() => _ServiceFormScreenState();
}

class _ServiceFormScreenState extends State<ServiceFormScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _service;
  late final TextEditingController _odometer;
  late final TextEditingController _cost;
  late final TextEditingController _shop;
  late final TextEditingController _note;
  late DateTime _date;
  String? _odometerError;
  bool _saving = false;

  // Photo: a new file picked now, or the link already saved on the record.
  final CloudinaryService _cloudinary = CloudinaryService();
  File? _newPhoto;
  String? _imageUrl;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final r = widget.existing;
    _service = TextEditingController(
        text: r?.serviceName ?? widget.initialServiceName ?? '');
    _odometer = TextEditingController(
      text: r?.odometer?.toString() ??
          (r == null && widget.vehicle.usesOdometer
              ? widget.vehicle.odometer.toString()
              : ''),
    );
    _cost = TextEditingController(
        text: r == null ? '' : r.cost.toStringAsFixed(2));
    _shop = TextEditingController(text: r?.shop ?? '');
    _note = TextEditingController(text: r?.note ?? '');
    _date = r?.date ?? DateTime.now();
    _imageUrl = r?.imageUrl;
  }

  @override
  void dispose() {
    _service.dispose();
    _odometer.dispose();
    _cost.dispose();
    _shop.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _pickPhoto() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera),
              title: const Text('Take a photo'),
              onTap: () => Navigator.of(ctx).pop(ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.of(ctx).pop(ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;
    try {
      final file = await _cloudinary.pickImage(source);
      if (file != null && mounted) setState(() => _newPhoto = file);
    } on AppException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _submit() async {
    setState(() => _odometerError = null);
    if (!_formKey.currentState!.validate()) return;

    final vehicle = widget.vehicle;
    final odometerText = _odometer.text.trim().replaceAll(',', '');
    final int? odometer = (vehicle.usesOdometer && odometerText.isNotEmpty)
        ? int.parse(odometerText)
        : null;

    // A back-dated service may have a lower odometer than the vehicle now has.
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final isBackDated =
        DateTime(_date.year, _date.month, _date.day).isBefore(today);

    if (odometer != null && !isBackDated && !_isEdit) {
      final check = OdometerValidator.check(
          newReading: odometer, current: vehicle.odometer);
      if (check == OdometerCheck.tooLow) {
        setState(() => _odometerError =
            'Lower than your last reading (${Formatters.km(vehicle.odometer)}). '
            'If this is an older service, change the date.');
        return;
      }
      if (check == OdometerCheck.bigJump) {
        final ok = await showConfirmDialog(
          context,
          title: 'Big jump. Is this right?',
          message: 'This is ${Formatters.km(odometer - vehicle.odometer)} more '
              'than your last reading. A typed extra digit is easy to miss.',
          confirmLabel: 'Yes, save',
        );
        if (!ok || !mounted) return;
      }
    }

    setState(() => _saving = true);

    // Upload a newly picked photo first. Only its link is saved in Firestore.
    String? imageUrl = _imageUrl;
    if (_newPhoto != null) {
      try {
        imageUrl = await _cloudinary.upload(_newPhoto!);
      } on AppException catch (e) {
        if (!mounted) return;
        setState(() => _saving = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
        return;
      }
    }

    if (!mounted) return;

    final record = ServiceRecord(
      id: widget.existing?.id,
      vehicleId: vehicle.id!,
      serviceName: _service.text.trim(),
      date: _date,
      odometer: odometer,
      cost: double.parse(_cost.text.trim().replaceAll(',', '')),
      shop: _shop.text.trim(),
      note: _note.text.trim(),
      imageUrl: imageUrl,
    );

    final services = context.read<ServiceController>();
    final vehicles = context.read<VehicleController>();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);

    final result =
        _isEdit ? await services.update(record) : await services.create(record);

    if (result.success && odometer != null) {
      await vehicles.raiseOdometerIfHigher(vehicle, odometer);
    }

    if (!mounted) return;
    setState(() => _saving = false);
    messenger.showSnackBar(SnackBar(content: Text(result.message)));
    if (result.success) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final vehicle = widget.vehicle;
    final rules = context.watch<ReminderController>().rules;
    final suggestions = rules.isNotEmpty
        ? [for (final r in rules) r.serviceName]
        : AppConstants.serviceSuggestions(vehicle.type);
    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? 'Edit service' : 'Add service')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Chip(
                avatar: const Icon(Icons.two_wheeler, size: 18),
                label: Text(vehicle.vehicName),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _service,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Service name *',
                border: OutlineInputBorder(),
              ),
              validator: (v) => Validators.required(v, field: 'Service name'),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final name in suggestions)
                  ActionChip(
                    label: Text(name),
                    onPressed: () => setState(() => _service.text = name),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            InkWell(
              onTap: _pickDate,
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Date *',
                  border: OutlineInputBorder(),
                  suffixIcon: Icon(Icons.calendar_today),
                ),
                child: Text(Formatters.date(_date)),
              ),
            ),
            const SizedBox(height: 16),
            if (vehicle.usesOdometer) ...[
              TextFormField(
                controller: _odometer,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Odometer (km)',
                  helperText: 'Optional. Leave empty if you do not know it.',
                  errorText: _odometerError,
                  border: const OutlineInputBorder(),
                ),
                validator: Validators.optionalOdometer,
                onChanged: (_) {
                  if (_odometerError != null) {
                    setState(() => _odometerError = null);
                  }
                },
              ),
              const SizedBox(height: 16),
            ],
            TextFormField(
              controller: _cost,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Cost *',
                prefixText: '₱ ',
                border: OutlineInputBorder(),
              ),
              validator: Validators.cost,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _shop,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Shop',
                helperText: 'Leave empty or type DIY for your own work.',
                border: OutlineInputBorder(),
              ),
              validator: (v) =>
                  Validators.optionalText(v, field: 'Shop', max: 60),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _note,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Note',
                border: OutlineInputBorder(),
              ),
              validator: (v) => Validators.optionalText(v, field: 'Note'),
            ),
            const SizedBox(height: 16),
            Text('Photo', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 4),
            Text(
              'Optional. A receipt or the part you bought.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            if (_newPhoto != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.file(
                  _newPhoto!,
                  height: 180,
                  width: double.infinity,
                  fit: BoxFit.cover,
                ),
              )
            else if (_imageUrl != null)
              NetworkPhoto(url: _imageUrl!, height: 180, width: double.infinity),
            const SizedBox(height: 8),
            Row(
              children: [
                OutlinedButton.icon(
                  onPressed: _saving ? null : _pickPhoto,
                  icon: const Icon(Icons.add_a_photo_outlined),
                  label: Text(_newPhoto != null || _imageUrl != null
                      ? 'Change photo'
                      : 'Add photo'),
                ),
                const SizedBox(width: 8),
                if (_newPhoto != null || _imageUrl != null)
                  TextButton(
                    onPressed: _saving
                        ? null
                        : () => setState(() {
                              _newPhoto = null;
                              _imageUrl = null;
                            }),
                    child: const Text('Remove'),
                  ),
              ],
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
                  : Text(_isEdit ? 'Save changes' : 'Save service'),
            ),
          ],
        ),
      ),
    );
  }
}
