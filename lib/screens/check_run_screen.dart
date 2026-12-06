import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../controllers/check_controller.dart';
import '../logic/checklists.dart';
import '../models/check_session.dart';
import '../models/vehicle.dart';
import '../services/cloudinary_service.dart';
import '../utils/app_exception.dart';
import '../utils/validators.dart';

void openCheckRun(BuildContext context, Vehicle vehicle, Checklist checklist) {
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => CheckRunScreen(vehicle: vehicle, checklist: checklist),
    ),
  );
}

/// VIEW (CREATE): go through a checklist and save the result.
class CheckRunScreen extends StatefulWidget {
  const CheckRunScreen(
      {super.key, required this.vehicle, required this.checklist});

  final Vehicle vehicle;
  final Checklist checklist;

  @override
  State<CheckRunScreen> createState() => _CheckRunScreenState();
}

class _CheckRunScreenState extends State<CheckRunScreen> {
  final _formKey = GlobalKey<FormState>();
  late final List<CheckStatus> _status;
  late final List<TextEditingController> _notes;
  late final List<File?> _photos; // optional photo of a problem
  final CloudinaryService _cloudinary = CloudinaryService();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final count = widget.checklist.items.length;
    _status = List<CheckStatus>.filled(count, CheckStatus.unchecked);
    _notes = List.generate(count, (_) => TextEditingController());
    _photos = List<File?>.filled(count, null);
  }

  @override
  void dispose() {
    for (final c in _notes) {
      c.dispose();
    }
    super.dispose();
  }

  void _set(int index, CheckStatus status) {
    setState(() {
      // Tapping the chosen state again clears it.
      _status[index] = _status[index] == status ? CheckStatus.unchecked : status;
    });
  }

  void _markRestOk() {
    setState(() {
      for (var i = 0; i < _status.length; i++) {
        if (_status[i] == CheckStatus.unchecked) _status[i] = CheckStatus.ok;
      }
    });
  }

  Future<void> _pickPhoto(int index) async {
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
      if (file != null && mounted) setState(() => _photos[index] = file);
    } on AppException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _save() async {
    final messenger = ScaffoldMessenger.of(context);
    if (_status.every((s) => s == CheckStatus.unchecked)) {
      messenger.showSnackBar(const SnackBar(
          content: Text('Mark at least one item before saving.')));
      return;
    }
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);

    // Upload the problem photos first. Only their links are saved in Firestore.
    final urls = List<String?>.filled(_status.length, null);
    for (var i = 0; i < _status.length; i++) {
      final photo = _photos[i];
      if (_status[i] == CheckStatus.problem && photo != null) {
        try {
          urls[i] = await _cloudinary.upload(photo);
        } on AppException catch (e) {
          if (!mounted) return;
          setState(() => _saving = false);
          messenger.showSnackBar(SnackBar(content: Text(e.message)));
          return;
        }
      }
    }
    if (!mounted) return;

    final items = [
      for (var i = 0; i < widget.checklist.items.length; i++)
        CheckItem(
          code: widget.checklist.items[i].code,
          label: widget.checklist.items[i].label,
          status: _status[i],
          note: _status[i] == CheckStatus.problem ? _notes[i].text.trim() : '',
          imageUrl: _status[i] == CheckStatus.problem ? urls[i] : null,
        ),
    ];

    final session = CheckSession(
      vehicleId: widget.vehicle.id!,
      checklist: widget.checklist.name,
      date: DateTime.now(),
      items: items,
    );

    final controller = context.read<CheckController>();
    final navigator = Navigator.of(context);
    final result = await controller.create(session);
    if (!mounted) return;
    setState(() => _saving = false);
    messenger.showSnackBar(SnackBar(content: Text(result.message)));
    if (result.success) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final items = widget.checklist.items;
    return Scaffold(
      appBar: AppBar(title: Text(widget.checklist.name)),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${widget.vehicle.vehicName} · tap a state for each item',
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
                TextButton(
                  onPressed: _saving ? null : _markRestOk,
                  child: const Text('Mark rest OK'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (var i = 0; i < items.length; i++)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${items[i].code} · ${items[i].label}',
                              style: theme.textTheme.titleSmall,
                            ),
                          ),
                          ChoiceChip(
                            label: const Text('OK'),
                            selected: _status[i] == CheckStatus.ok,
                            onSelected: _saving
                                ? null
                                : (_) => _set(i, CheckStatus.ok),
                          ),
                          const SizedBox(width: 8),
                          ChoiceChip(
                            label: const Text('Problem'),
                            // Red when selected, so a problem stands out.
                            selectedColor: theme.colorScheme.errorContainer,
                            checkmarkColor: theme.colorScheme.error,
                            labelStyle: TextStyle(
                              color: _status[i] == CheckStatus.problem
                                  ? theme.colorScheme.error
                                  : null,
                              fontWeight: _status[i] == CheckStatus.problem
                                  ? FontWeight.w600
                                  : null,
                            ),
                            side: _status[i] == CheckStatus.problem
                                ? BorderSide(color: theme.colorScheme.error)
                                : null,
                            selected: _status[i] == CheckStatus.problem,
                            onSelected: _saving
                                ? null
                                : (_) => _set(i, CheckStatus.problem),
                          ),
                        ],
                      ),
                      if (_status[i] == CheckStatus.problem) ...[
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: _notes[i],
                          textCapitalization: TextCapitalization.sentences,
                          decoration: const InputDecoration(
                            labelText: 'What is wrong? *',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          validator: (v) => Validators.required(v,
                              field: 'A short note', max: 100),
                        ),
                        const SizedBox(height: 8),
                        if (_photos[i] != null)
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.file(
                              _photos[i]!,
                              height: 140,
                              width: double.infinity,
                              fit: BoxFit.cover,
                            ),
                          ),
                        Row(
                          children: [
                            OutlinedButton.icon(
                              onPressed: _saving ? null : () => _pickPhoto(i),
                              icon: const Icon(Icons.add_a_photo_outlined),
                              label: Text(_photos[i] != null
                                  ? 'Change photo'
                                  : 'Add photo (optional)'),
                            ),
                            const SizedBox(width: 8),
                            if (_photos[i] != null)
                              TextButton(
                                onPressed: _saving
                                    ? null
                                    : () => setState(() => _photos[i] = null),
                                child: const Text('Remove'),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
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
                  : const Text('Save check'),
            ),
          ],
        ),
      ),
    );
  }
}