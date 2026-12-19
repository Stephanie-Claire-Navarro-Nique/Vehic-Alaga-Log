import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../controllers/document_controller.dart';
import '../logic/document_status.dart';
import '../models/vehicle.dart';
import '../models/vehicle_document.dart';
import '../services/cloudinary_service.dart';
import '../services/document_service.dart';
import '../services/pending_photo_service.dart';
import '../utils/app_exception.dart';
import '../utils/formatters.dart';
import '../utils/validators.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/network_photo.dart';
import '../widgets/car_loader.dart';
import '../widgets/choice_field.dart';

void openDocumentForm(BuildContext context, Vehicle? vehicle,
    {VehicleDocument? existing, bool license = false}) {
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => DocumentFormScreen(
        vehicle: vehicle,
        existing: existing,
        license: license || existing?.type == DocumentTypes.license,
      ),
    ),
  );
}

/// VIEW (CREATE, UPDATE and DELETE): one form for adding and editing a document.
class DocumentFormScreen extends StatefulWidget {
  const DocumentFormScreen({
    super.key,
    required this.vehicle,
    this.existing,
    this.license = false,
  });

  final Vehicle? vehicle; // only null for the driver license
  final bool license; // true = the owner's license, not a vehicle paper
  final VehicleDocument? existing; // null = add, not null = edit

  @override
  State<DocumentFormScreen> createState() => _DocumentFormScreenState();
}

class _DocumentFormScreenState extends State<DocumentFormScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _title;
  late final TextEditingController _note;
  DateTime? _expiresOn;
  String? _dateError;
  bool _saving = false;

  // Photo: a new file picked now, or the link already saved on the document.
  final CloudinaryService _cloudinary = CloudinaryService();
  File? _newPhoto;
  String? _imageUrl;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final d = widget.existing;
    _title = TextEditingController(
        text: d?.title ??
            (widget.license
                ? DocumentTypes.defaultTitle(DocumentTypes.license)
                : ''));
    _note = TextEditingController(text: d?.note ?? '');
    _expiresOn = d?.expiresOn;
    _imageUrl = d?.imageUrl;
  }

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  /// The type comes from the chosen title. Any other title is "Other".
  String _typeFor(String title) {
    if (widget.license) return DocumentTypes.license;
    // An older record keeps its type while its title stays the same.
    final old = widget.existing;
    if (old != null && old.title == title) return old.type;
    return DocumentTypes.typeForTitle(title);
  }

  /// Papers an "Other" vehicle does not have are left out of its dropdown.
  Set<String> get _hiddenTitles =>
      DocumentTypes.hiddenTitles(widget.vehicle!.documentTypes);

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _expiresOn ?? now,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() {
        _expiresOn = picked;
        _dateError = null;
      });
    }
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
    setState(() => _dateError = null);
    final valid = _formKey.currentState!.validate();
    if (_expiresOn == null) {
      setState(() => _dateError = 'Choose the expiry date');
      return;
    }
    if (!valid) return;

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

    final doc = VehicleDocument(
      id: widget.existing?.id,
      vehicleId: widget.license ? '' : widget.vehicle!.id!,
      type: _typeFor(_title.text.trim()),
      title: _title.text.trim(),
      expiresOn: _expiresOn!,
      note: _note.text.trim(),
      imageUrl: imageUrl,
    );

    final docs = context.read<DocumentController>();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final pending = context.read<PendingPhotoService>();

    // A new entry whose photo waits gets its id now, so the photo can find
    // the entry when it is finally uploaded.
    final photoDocId = _isEdit
        ? widget.existing!.id
        : (photoWaits ? docs.newId() : null);
    final result = _isEdit
        ? await docs.update(doc)
        : await docs.create(doc, id: photoDocId);
    if (result.success && photoWaits && photoDocId != null) {
      await pending.addField(
        collection: DocumentService.collectionName,
        docId: photoDocId,
        file: _newPhoto!,
      );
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

  Future<void> _delete() async {
    final id = widget.existing?.id;
    if (id == null) return;
    final docs = context.read<DocumentController>();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete this document?',
      message: '${widget.existing!.title} will be removed. '
          'This cannot be undone.',
    );
    if (!confirmed) return;

    setState(() => _saving = true);
    final result = await docs.delete(id);
    if (!mounted) return;
    setState(() => _saving = false);
    messenger.showSnackBar(SnackBar(content: Text(result.message)));
    if (result.success) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? 'Edit document' : 'Add document')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Chip(
                avatar: const Icon(Icons.description_outlined, size: 18),
                label: Text(widget.license
                    ? 'All your vehicles'
                    : widget.vehicle!.vehicName),
              ),
            ),
            const SizedBox(height: 12),
            // The driver license always has the same title.
            if (widget.license)
              TextFormField(
                controller: _title,
                readOnly: true,
                decoration: const InputDecoration(
                  labelText: 'Title',
                  border: OutlineInputBorder(),
                ),
              )
            else
              ChoiceField(
                controller: _title,
                label: 'Title *',
                kind: 'document',
                scope: widget.vehicle!.type,
                hidden: _hiddenTitles,
                validator: (v) => Validators.required(v, field: 'Title'),
              ),
            const SizedBox(height: 16),
            InkWell(
              onTap: _saving ? null : _pickDate,
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: 'Expires on *',
                  errorText: _dateError,
                  border: const OutlineInputBorder(),
                  suffixIcon: const Icon(Icons.calendar_today),
                ),
                child: Text(
                  _expiresOn == null
                      ? 'Choose a date'
                      : Formatters.date(_expiresOn!),
                  style: _expiresOn == null
                      ? TextStyle(color: theme.colorScheme.onSurfaceVariant)
                      : null,
                ),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _note,
              maxLines: 2,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Note',
                helperText: 'Optional. Policy number, plate, anything useful.',
                border: OutlineInputBorder(),
              ),
              validator: (v) => Validators.optionalText(v, field: 'Note'),
            ),
            const SizedBox(height: 16),
            Text('Photo', style: theme.textTheme.labelLarge),
            const SizedBox(height: 4),
            Text(
              'Optional. A picture of the paper or card.',
              style: theme.textTheme.bodySmall,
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
                  : Text(_isEdit ? 'Save changes' : 'Save document'),
            ),
            if (_isEdit) ...[
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: _saving ? null : _delete,
                style: OutlinedButton.styleFrom(
                  foregroundColor: theme.colorScheme.error,
                ),
                child: const Text('Delete document'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
