import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../controllers/service_controller.dart';
import '../controllers/vehicle_controller.dart';
import '../logic/service_odometer_rules.dart';
import '../models/service_record.dart';
import '../models/vehicle.dart';
import '../services/cloudinary_service.dart';
import '../services/pending_photo_service.dart';
import '../utils/app_constants.dart';
import '../utils/app_exception.dart';
import '../utils/formatters.dart';
import '../utils/odometer_validator.dart';
import '../utils/validators.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/network_photo.dart';
import '../widgets/car_loader.dart';
import '../widgets/choice_field.dart';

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

    // Back-dated or edited services must fit between their neighbors by date.
    final isBackDated = ServiceOdometerRules.isBackDated(_date, DateTime.now());

    if (odometer != null) {
      if (isBackDated || _isEdit) {
        final others = context
            .read<ServiceController>()
            .allRecords
            .where((r) => r.id != widget.existing?.id && r.odometer != null)
            .map((r) => OdometerPoint(r.date, r.odometer!))
            .toList();
        final found = ServiceOdometerRules.check(
          reading: odometer,
          date: _date,
          others: others,
          vehicleOdometer: isBackDated ? vehicle.odometer : null,
        );
        if (!found.ok) {
          final km = Formatters.km(found.limit!);
          setState(() => _odometerError = switch (found.problem) {
                ServiceOdometerProblem.belowPrevious =>
                  'Lower than an older service ($km). '
                      'Check the number or the date.',
                ServiceOdometerProblem.aboveNext =>
                  'Higher than a newer service ($km). '
                      'Check the number or the date.',
                _ => "Higher than the vehicle's current odometer ($km). "
                    'Update the odometer first, or check the number.',
              });
          return;
        }
      } else {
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
    }

    setState(() => _saving = true);

    // Upload a newly picked photo first. Only its link is saved in Firestore.
    // With no internet the photo waits on the phone and uploads later.
    String? imageUrl = _imageUrl;
    var photoWaits = false;
    if (_newPhoto != null) {
      if (await _cloudinary.canReach()) {
        try {
          imageUrl = await _cloudinary.upload(_newPhoto!);
        } on AppException catch (e) {
          if (!mounted) return;
          setState(() => _saving = false);
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(e.message)));
          return;
        }
      } else {
        photoWaits = true;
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
    final pending = context.read<PendingPhotoService>();

    // A new entry whose photo waits gets its id now, so the photo can find
    // the entry when it is finally uploaded.
    final photoDocId = _isEdit
        ? widget.existing!.id
        : (photoWaits ? services.newId() : null);
    final result = _isEdit
        ? await services.update(record)
        : await services.create(record, id: photoDocId);
    if (result.success && photoWaits && photoDocId != null) {
      await pending.addField(
        collection: AppConstants.recordsCollection,
        docId: photoDocId,
        file: _newPhoto!,
      );
    }

    if (result.success && odometer != null && !isBackDated) {
      await vehicles.raiseOdometerIfHigher(vehicle, odometer);
    }

    if (!mounted) return;
    setState(() => _saving = false);
    messenger.showSnackBar(SnackBar(
      content: Text(photoWaits && result.success
          ? '${result.message} $kPhotoWaitsMessage'
          : result.message),
    ));
    if (result.success) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final vehicle = widget.vehicle;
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
            ChoiceField(
              controller: _service,
              label: 'Service name *',
              kind: 'service',
              scope: vehicle.type,
              validator: (v) => Validators.required(v, field: 'Service name'),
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
                  ? const CarLoader()
                  : Text(_isEdit ? 'Save changes' : 'Save service'),
            ),
          ],
        ),
      ),
    );
  }
}
