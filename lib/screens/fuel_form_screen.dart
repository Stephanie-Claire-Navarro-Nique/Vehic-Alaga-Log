import 'dart:io';

import 'package:flutter/services.dart' show FilteringTextInputFormatter;
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../controllers/fuel_controller.dart';
import '../controllers/vehicle_controller.dart';
import '../models/fuel_log.dart';
import '../models/vehicle.dart';
import '../services/cloudinary_service.dart';
import '../services/fuel_service.dart';
import '../services/pending_photo_service.dart';
import '../utils/app_exception.dart';
import '../utils/formatters.dart';
import '../utils/fuel_validators.dart';
import '../utils/odometer_validator.dart';
import '../utils/validators.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/network_photo.dart';
import '../widgets/car_loader.dart';

void openFuelForm(BuildContext context, Vehicle vehicle, {FuelLog? existing}) {
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => FuelFormScreen(vehicle: vehicle, existing: existing),
    ),
  );
}

/// VIEW (CREATE and UPDATE): one form used for adding and editing a fill-up.
class FuelFormScreen extends StatefulWidget {
  const FuelFormScreen({super.key, required this.vehicle, this.existing});

  final Vehicle vehicle;
  final FuelLog? existing; // null = add, not null = edit

  @override
  State<FuelFormScreen> createState() => _FuelFormScreenState();
}

class _FuelFormScreenState extends State<FuelFormScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _odometer;
  late final TextEditingController _liters;
  late final TextEditingController _price;
  late final TextEditingController _total;
  late DateTime _date;
  late bool _fullTank;
  String? _odometerError;
  bool _saving = false;

  // Photo: a new file picked now, or the link already saved on the entry.
  final CloudinaryService _cloudinary = CloudinaryService();
  File? _newPhoto;
  String? _imageUrl;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final f = widget.existing;
    _odometer = TextEditingController(
        text: f?.odometer.toString() ?? widget.vehicle.odometer.toString());
    _liters = TextEditingController(text: f?.liters.toString() ?? '');
    _price = TextEditingController(text: f?.pricePerLiter.toString() ?? '');
    _total =
        TextEditingController(text: f == null ? '' : f.totalCost.toStringAsFixed(2));
    _date = f?.date ?? DateTime.now();
    _fullTank = f?.fullTank ?? true;
    _imageUrl = f?.imageUrl;
  }

  @override
  void dispose() {
    _odometer.dispose();
    _liters.dispose();
    _price.dispose();
    _total.dispose();
    super.dispose();
  }

  double? _number(String text) =>
      double.tryParse(text.trim().replaceAll(RegExp(r'[^0-9.]'), ''));

  /// Total cost = liters x price per liter. It is worked out automatically
  /// and cannot be typed by hand.
  void _recalculateTotal() {
    final liters = _number(_liters.text);
    final price = _number(_price.text);
    setState(() {
      _total.text =
          (liters == null || price == null) ? '' : (liters * price).toStringAsFixed(2);
    });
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
    final odometer = int.parse(_odometer.text.trim().replaceAll(',', ''));

    // A back-dated fill-up may have a lower odometer than the vehicle now has.
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final isBackDated =
        DateTime(_date.year, _date.month, _date.day).isBefore(today);

    if (!isBackDated && !_isEdit) {
      final check = OdometerValidator.check(
          newReading: odometer, current: vehicle.odometer);
      if (check == OdometerCheck.tooLow) {
        setState(() => _odometerError =
            'Lower than your last reading (${Formatters.km(vehicle.odometer)}). '
            'If this is an older fill-up, change the date.');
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

    final log = FuelLog(
      id: widget.existing?.id,
      vehicleId: vehicle.id!,
      date: _date,
      odometer: odometer,
      liters: _number(_liters.text)!,
      pricePerLiter: _number(_price.text)!,
      totalCost: _number(_total.text)!,
      fullTank: _fullTank,
      imageUrl: imageUrl,
    );

    final fuel = context.read<FuelController>();
    final vehicles = context.read<VehicleController>();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final pending = context.read<PendingPhotoService>();

    // A new entry whose photo waits gets its id now, so the photo can find
    // the entry when it is finally uploaded.
    final photoDocId = _isEdit
        ? widget.existing!.id
        : (photoWaits ? fuel.newId() : null);
    final result = _isEdit
        ? await fuel.update(log)
        : await fuel.create(log, id: photoDocId);
    if (result.success && photoWaits && photoDocId != null) {
      await pending.addField(
        collection: FuelService.collectionName,
        docId: photoDocId,
        file: _newPhoto!,
      );
    }

    if (result.success) {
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
      appBar: AppBar(title: Text(_isEdit ? 'Edit fuel' : 'Add fuel')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Chip(
                avatar: const Icon(Icons.local_gas_station, size: 18),
                label: Text(vehicle.vehicName),
              ),
            ),
            const SizedBox(height: 12),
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
            TextFormField(
              controller: _odometer,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Odometer (km) *',
                errorText: _odometerError,
                border: const OutlineInputBorder(),
              ),
              validator: Validators.requiredOdometer,
              onChanged: (_) {
                if (_odometerError != null) {
                  setState(() => _odometerError = null);
                }
              },
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _liters,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Liters *',
                      border: OutlineInputBorder(),
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                    ],
                    validator: FuelValidators.liters,
                    onChanged: (_) => _recalculateTotal(),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _price,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Price per liter *',
                      prefixText: '₱ ',
                      border: OutlineInputBorder(),
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                    ],
                    validator: FuelValidators.pricePerLiter,
                    onChanged: (_) => _recalculateTotal(),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _total,
              readOnly: true,
              decoration: const InputDecoration(
                labelText: 'Total cost',
                helperText: 'Worked out automatically: liters x price per liter.',
                prefixText: '₱ ',
                border: OutlineInputBorder(),
                filled: true,
              ),
              validator: (v) => (v ?? '').trim().isEmpty
                  ? 'Enter the liters and price per liter first'
                  : null,
            ),
            const SizedBox(height: 8),
            Card(
              child: SwitchListTile(
                title: const Text('Full tank'),
                subtitle: const Text(
                    'Needed to work out km/L. Turn off for a partial fill.'),
                value: _fullTank,
                onChanged: (v) => setState(() => _fullTank = v),
              ),
            ),
            const SizedBox(height: 8),
            Text('Photo', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 4),
            Text(
              'Optional. The receipt or the pump.',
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
                  : Text(_isEdit ? 'Save changes' : 'Save fuel'),
            ),
          ],
        ),
      ),
    );
  }
}