import 'package:material_ui/material_ui.dart';

import '../controllers/backup_controller.dart';
import '../logic/backup_codec.dart';
import '../utils/app_exception.dart';
import '../utils/formatters.dart';
import '../widgets/confirm_dialog.dart';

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
    ].join(', ');
  }

  Future<void> _backup() async {
    final result = await _controller.backup();
    if (mounted) _snack(result.message);
  }

  Future<void> _export({required bool pdf}) async {
    final kind = await showModalBottomSheet<CsvKind>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.build_outlined),
              title: const Text('Service history'),
              subtitle: const Text('All vehicles, one row per service'),
              onTap: () => Navigator.of(ctx).pop(CsvKind.services),
            ),
            ListTile(
              leading: const Icon(Icons.local_gas_station_outlined),
              title: const Text('Fuel log'),
              subtitle: const Text('All vehicles, one row per fill-up'),
              onTap: () => Navigator.of(ctx).pop(CsvKind.fuel),
            ),
          ],
        ),
      ),
    );
    if (kind == null) return;
    final result = pdf
        ? await _controller.exportPdf(kind)
        : await _controller.exportCsv(kind);
    if (mounted) _snack(result.message);
  }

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
          'They are added as new copies. Nothing you have now is deleted. '
          'If this file came from this same account, you will have duplicates.',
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
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Restore finished'),
          content: Text('Added ${_countLine(summary.counts)}.$skipped'),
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
                    const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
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
