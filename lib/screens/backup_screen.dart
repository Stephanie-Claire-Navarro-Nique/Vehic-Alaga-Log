import 'package:material_ui/material_ui.dart';

import '../controllers/backup_controller.dart';
import '../logic/backup_codec.dart';
import '../logic/export_period.dart';
import '../utils/app_exception.dart';
import '../utils/formatters.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/car_loader.dart';

/// VIEW: back up all data to a file, export CSV or PDF, and restore from a file.
class BackupScreen extends StatefulWidget {
  const BackupScreen({super.key});

  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  final BackupController _controller = BackupController();

  @override
  void initState() {
    super.initState();
    _controller.load();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  String _size(int? bytes) {
    if (bytes == null) return '';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  static String _plural(int n, String one, String many) =>
      '$n ${n == 1 ? one : many}';

  String _countLine(Map<String, int> c) {
    return [
      _plural(c['vehicles'] ?? 0, 'vehicle', 'vehicles'),
      _plural(c['service_records'] ?? 0, 'service', 'services'),
      _plural(c['fuel_logs'] ?? 0, 'fuel entry', 'fuel entries'),
      _plural(c['check_sessions'] ?? 0, 'check', 'checks'),
      _plural(c['reminder_rules'] ?? 0, 'reminder rule', 'reminder rules'),
      _plural(c['documents'] ?? 0, 'document', 'documents'),
      if ((c['choices'] ?? 0) > 0)
        _plural(c['choices']!, 'dropdown list', 'dropdown lists'),
    ].join(', ');
  }

  Future<void> _backup() async {
    final result = await _controller.backup();
    if (mounted) _snack(result.message);
  }

  Future<void> _export({required bool pdf}) async {
    final kind = await showModalBottomSheet<ExportKind>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final o in _kindOptions)
                ListTile(
                  leading: Icon(o.icon),
                  title: Text(o.title),
                  subtitle: Text(o.subtitle),
                  onTap: () => Navigator.of(ctx).pop(o.kind),
                ),
            ],
          ),
        ),
      ),
    );
    if (kind == null || !mounted) return;

    // Vehicles have no date, so they are always exported in full.
    var period = ExportPeriod.all();
    if (kind != ExportKind.vehicles) {
      final picked = await showDialog<ExportPeriod>(
        context: context,
        builder: (_) => _PeriodDialog(kind: kind),
      );
      if (picked == null || !mounted) return;
      period = picked;
    }

    final result = pdf
        ? await _controller.exportPdf(kind, period)
        : await _controller.exportCsv(kind, period);
    if (mounted) _snack(result.message);
  }

  static const _kindOptions = [
    _KindOption(ExportKind.services, Icons.build_outlined, 'Service history',
        'All vehicles, one row per service'),
    _KindOption(ExportKind.fuel, Icons.local_gas_station_outlined, 'Fuel log',
        'All vehicles, one row per fill-up'),
    _KindOption(ExportKind.checks, Icons.fact_check_outlined, 'Checks',
        'BLOWBAGETS, POWDER and other checks, one row per check'),
    _KindOption(ExportKind.documents, Icons.description_outlined, 'Documents',
        'Registration, insurance and more, with expiry status'),
    _KindOption(ExportKind.vehicles, Icons.two_wheeler_outlined, 'Vehicles',
        'Your vehicle list with make, model, year and plate'),
    _KindOption(ExportKind.all, Icons.library_books_outlined, 'Everything',
        'All five reports, as separate files'),
  ];

  Future<void> _restore() async {
    final BackupFile? file;
    try {
      file = await _controller.pickBackup();
    } on AppException catch (e) {
      _snack(e.message);
      return;
    }
    if (file == null || !mounted) return;

    final counts = {for (final n in BackupCodec.collections) n: file.count(n)};
    if (file.total == 0) {
      _snack('This backup has no data in it.');
      return;
    }

    final ok = await showConfirmDialog(
      context,
      title: 'Restore from this backup?',
      message: 'Backup made on ${Formatters.date(file.createdAt)}:\n'
          '${_countLine(counts)}.\n\n'
          'Anything not saved yet is added. Nothing you have now is deleted, '
          'and records that are already saved are not added again.',
      confirmLabel: 'Restore',
    );
    if (!ok || !mounted) return;

    try {
      final summary = await _controller.restore(file);
      if (!mounted) return;
      final skipped = summary.skipped == 0
          ? ''
          : '\n${summary.skipped} items were skipped because their vehicle '
              'is not in the file.';
      final same = summary.duplicates == 0
          ? ''
          : '\n${summary.duplicates} items were already saved and were not '
              'added again.';
      final added = summary.counts.values.every((n) => n == 0)
          ? 'Nothing new to add.'
          : 'Added ${_countLine(summary.counts)}.';
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Restore finished'),
          content: Text('$added$same$skipped'),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    } on AppException catch (e) {
      if (mounted) _snack(e.message);
    } catch (_) {
      if (mounted) _snack('Something went wrong. Please try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Backup and export')),
      body: ListenableBuilder(
        listenable: _controller,
        builder: (context, _) {
          final busy = _controller.isBusy;
          final last = _controller.lastBackupAt;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: ListTile(
                  leading: const Icon(Icons.history),
                  title: const Text('Last backup file'),
                  subtitle: Text(last == null
                      ? 'No backup yet'
                      : '${Formatters.date(last)} · ${_size(_controller.lastBackupBytes)}'),
                ),
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: busy ? null : _backup,
                icon: const Icon(Icons.backup_outlined),
                label: const Text('Back up database'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: busy ? null : () => _export(pdf: false),
                icon: const Icon(Icons.table_chart_outlined),
                label: const Text('Export CSV'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: busy ? null : () => _export(pdf: true),
                icon: const Icon(Icons.picture_as_pdf_outlined),
                label: const Text('Export PDF'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: busy ? null : _restore,
                icon: const Icon(Icons.restore),
                label: const Text('Restore from file'),
              ),
              if (busy) ...[
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const CarLoader(),
                    const SizedBox(width: 12),
                    Text(_controller.busyLabel ?? ''),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              Text(
                'The backup file has your vehicles, services, fuel entries, '
                'checks, reminder rules and document details. Photos stay in '
                'Cloudinary, and the file keeps their links.',
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
              Text(
                'Save the backup somewhere outside your phone, such as Google '
                'Drive or your email. Test the restore once before you rely on it.',
                style: theme.textTheme.bodySmall,
              ),
            ],
          );
        },
      ),
    );
  }
}

class _KindOption {
  const _KindOption(this.kind, this.icon, this.title, this.subtitle);
  final ExportKind kind;
  final IconData icon;
  final String title;
  final String subtitle;
}

/// Asks which dates to export: all, or one day, week, month or year.
class _PeriodDialog extends StatefulWidget {
  const _PeriodDialog({required this.kind});
  final ExportKind kind;

  @override
  State<_PeriodDialog> createState() => _PeriodDialogState();
}

class _PeriodDialogState extends State<_PeriodDialog> {
  PeriodType _type = PeriodType.all;
  DateTime _anchor = DateTime.now();

  static const _names = {
    PeriodType.all: 'All dates',
    PeriodType.day: 'Day',
    PeriodType.week: 'Week',
    PeriodType.month: 'Month',
    PeriodType.year: 'Year',
  };

  ExportPeriod get _period => _type == PeriodType.all
      ? ExportPeriod.all()
      : ExportPeriod(_type, _anchor);

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _anchor,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      initialDatePickerMode:
          _type == PeriodType.year ? DatePickerMode.year : DatePickerMode.day,
      helpText: switch (_type) {
        PeriodType.week => 'Pick any day in the week',
        PeriodType.month => 'Pick any day in the month',
        PeriodType.year => 'Pick the year',
        _ => 'Pick the day',
      },
    );
    if (picked != null) setState(() => _anchor = picked);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final byExpiry =
        widget.kind == ExportKind.documents || widget.kind == ExportKind.all;
    return AlertDialog(
      title: const Text('Which dates?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              children: [
                for (final t in PeriodType.values)
                  ChoiceChip(
                    label: Text(_names[t]!),
                    selected: _type == t,
                    onSelected: (_) => setState(() => _type = t),
                  ),
              ],
            ),
            if (_type != PeriodType.all) ...[
              const SizedBox(height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.calendar_month_outlined),
                title: Text(_period.label),
                subtitle: const Text('Tap to change'),
                onTap: _pickDate,
              ),
            ],
            if (byExpiry) ...[
              const SizedBox(height: 8),
              Text(
                'Documents are filtered by their expiry date.',
                style: theme.textTheme.bodySmall,
              ),
            ],
            if (widget.kind == ExportKind.all) ...[
              const SizedBox(height: 4),
              Text(
                'Vehicles are always included in full.',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_period),
          child: const Text('Export'),
        ),
      ],
    );
  }
}
