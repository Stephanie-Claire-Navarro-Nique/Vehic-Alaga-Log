import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show ChangeNotifier, debugPrint;
import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';

import '../logic/account_label.dart';
import '../logic/backup_codec.dart';
import '../logic/csv_export.dart';
import '../logic/export_period.dart';
import '../logic/export_tables.dart';
import '../logic/pdf_export.dart';
import '../logic/stats_calculator.dart';
import '../logic/stats_export.dart';
import '../services/auth_service.dart';
import '../services/backup_file_service.dart';
import '../services/backup_service.dart';
import '../utils/app_exception.dart';
import '../utils/operation_result.dart';

/// What to export. [all] means every report below, as separate files.
enum ExportKind { services, fuel, checks, documents, vehicles, all }

/// What a restore added.
class RestoreSummary {
  const RestoreSummary(this.counts, this.skipped, [this.duplicates = 0]);
  final Map<String, int> counts;
  final int skipped;
  final int duplicates;
}

/// CONTROLLER: backup, CSV and PDF export, and restore.
class BackupController extends ChangeNotifier {
  BackupController({BackupService? service, BackupFileService? files})
      : _service = service ?? BackupService(),
        _files = files ?? BackupFileService();

  final BackupService _service;
  final BackupFileService _files;

  SharedPreferences? _prefs;
  DateTime? _lastBackupAt;
  int? _lastBackupBytes;
  String? _busyLabel;

  DateTime? get lastBackupAt => _lastBackupAt;
  int? get lastBackupBytes => _lastBackupBytes;
  bool get isBusy => _busyLabel != null;
  String? get busyLabel => _busyLabel;

  String get _keyAt => 'backup_last_at_${AuthService().currentUser?.uid}';
  String get _keyBytes => 'backup_last_bytes_${AuthService().currentUser?.uid}';

  /// Loads when the last backup file was made (saved on this phone).
  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _prefs = prefs;
    final millis = prefs.getInt(_keyAt);
    _lastBackupAt =
        millis == null ? null : DateTime.fromMillisecondsSinceEpoch(millis);
    _lastBackupBytes = prefs.getInt(_keyBytes);
    notifyListeners();
  }

  void _setBusy(String? label) {
    _busyLabel = label;
    notifyListeners();
  }

  String _stamp() {
    final d = DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${d.year}-${two(d.month)}-${two(d.day)}';
  }

  /// Saves everything into one JSON file and opens the share sheet.
  Future<OperationResult> backup() async {
    _setBusy('Reading your data...');
    try {
      final data = await _service.read(BackupCodec.collections);
      final text = BackupCodec.encode(data, createdAt: DateTime.now());
      final bytes = Uint8List.fromList(utf8.encode(text));

      await _files.shareFile(
        bytes: bytes,
        fileName: 'vehic-alaga-backup-${_stamp()}.json',
        mimeType: 'application/json',
        subject: 'Vehic-Alaga Log backup',
      );

      final prefs = _prefs ?? await SharedPreferences.getInstance();
      _prefs = prefs;
      _lastBackupAt = DateTime.now();
      _lastBackupBytes = bytes.length;
      await prefs.setInt(_keyAt, _lastBackupAt!.millisecondsSinceEpoch);
      await prefs.setInt(_keyBytes, bytes.length);

      return const OperationResult(
        true,
        'Backup file created. Save it outside your phone, for example in '
        'Google Drive or your email.',
      );
    } on AppException catch (e) {
      return OperationResult(false, e.message);
    } catch (_) {
      return const OperationResult(
          false, 'Something went wrong. Please try again.');
    } finally {
      _setBusy(null);
    }
  }

  static const _collectionOf = {
    ExportKind.services: 'service_records',
    ExportKind.fuel: 'fuel_logs',
    ExportKind.checks: 'check_sessions',
    ExportKind.documents: 'documents',
    ExportKind.vehicles: 'vehicles',
  };

  // The date each report is filtered by.
  static const _dateFieldOf = {
    ExportKind.services: 'date',
    ExportKind.fuel: 'date',
    ExportKind.checks: 'date',
    ExportKind.documents: 'expiresOn', // documents are filtered by expiry date
  };

  static const _fileNameOf = {
    ExportKind.services: 'services',
    ExportKind.fuel: 'fuel',
    ExportKind.checks: 'checks',
    ExportKind.documents: 'documents',
    ExportKind.vehicles: 'vehicles',
  };

  /// A CSV file (or one per report for [ExportKind.all]).
  Future<OperationResult> exportCsv(ExportKind kind, ExportPeriod period) =>
      _export(kind, period, pdf: false);

  /// A PDF report (or one per report for [ExportKind.all]).
  Future<OperationResult> exportPdf(ExportKind kind, ExportPeriod period) =>
      _export(kind, period, pdf: true);

  Future<OperationResult> _export(ExportKind kind, ExportPeriod period,
      {required bool pdf}) async {
    _setBusy('Preparing the file...');
    try {
      final kinds = kind == ExportKind.all
          ? ExportKind.values.where((k) => k != ExportKind.all).toList()
          : [kind];
      final collections = <String>{
        'vehicles',
        for (final k in kinds) _collectionOf[k]!,
      };
      final data = await _service.read(collections.toList());
      final names = CsvExport.vehicleNames(data['vehicles'] ?? const []);
      final now = DateTime.now();

      Uint8List? logo;
      PdfFonts? fonts;
      if (pdf) {
        try {
          final regular = await rootBundle.load('assets/fonts/NotoSans-Regular.ttf');
          final bold = await rootBundle.load('assets/fonts/NotoSans-Bold.ttf');
          fonts = PdfFonts(
            regular.buffer.asUint8List(regular.offsetInBytes, regular.lengthInBytes),
            bold.buffer.asUint8List(bold.offsetInBytes, bold.lengthInBytes),
          );
        } catch (_) {
          fonts = null; // falls back to the built-in font
        }
        try {
          final asset = await rootBundle.load('assets/images/logo_title.png');
          logo = asset.buffer
              .asUint8List(asset.offsetInBytes, asset.lengthInBytes);
        } catch (_) {
          logo = null; // the report still works without the logo
        }
      }

      final files = <ExportFile>[];
      final sections = <PdfSection>[];
      for (final k in kinds) {
        final field = _dateFieldOf[k]; // null for vehicles: not filtered
        var docs = data[_collectionOf[k]!] ?? const <BackupDoc>[];
        if (field != null) docs = period.filter(docs, field);
        if (docs.isEmpty) continue; // nothing to put in this file

        final table = switch (k) {
          ExportKind.checks => ExportTables.checks(docs, names),
          ExportKind.vehicles => ExportTables.vehicles(docs),
          ExportKind.documents =>
            ExportTables.documents(docs, names, today: now),
          _ => null,
        };

        final tag = field == null ? 'all' : period.fileTag;
        final base = 'vehic-alaga-${_fileNameOf[k]}-$tag';
        final subtitle = field == null || period.isAll
            ? null
            : (field == 'expiresOn'
                ? 'Expiry date: ${period.label}'
                : period.label);

        if (pdf) {
          sections.add(switch (k) {
            ExportKind.services =>
              PdfExport.services(docs, names, subtitle: subtitle),
            ExportKind.fuel => PdfExport.fuel(docs, names,
                vehicles: data['vehicles'] ?? const [], subtitle: subtitle),
            _ => PdfExport.table(table!, docs, subtitle: subtitle),
          });
        } else {
          final text = switch (k) {
            ExportKind.services => CsvExport.services(docs, names),
            ExportKind.fuel => CsvExport.fuel(docs, names),
            _ => CsvExport.fromTable(table!),
          };
          files.add(ExportFile(
              Uint8List.fromList(utf8.encode(text)), '$base.csv', 'text/csv'));
        }
      }

      if (sections.isNotEmpty) {
        final used = {
          for (final s in sections)
            if (s.headers.first == 'Vehicle')
              for (final r in s.rows) r.first,
        };
        final user = AuthService().currentUser;
        final bytes = await PdfExport.report(
          sections,
          // The vehicles report already lists every vehicle.
          vehicles: [
            if (kind != ExportKind.vehicles)
              for (final v in data['vehicles'] ?? const <BackupDoc>[])
                if (kind == ExportKind.all || used.contains(names[v.id])) v,
          ],
          exportedBy:
              accountLabel(email: user?.email, displayName: user?.displayName),
          logo: logo,
          fonts: fonts,
          createdAt: now,
        );
        final base = kind == ExportKind.all
            ? 'vehic-alaga-report'
            : 'vehic-alaga-${_fileNameOf[kind]}';
        final tag = kind == ExportKind.vehicles ? 'all' : period.fileTag;
        files.add(ExportFile(bytes, '$base-$tag.pdf', 'application/pdf'));
      }

      if (files.isEmpty) {
        return OperationResult(
          false,
          period.isAll
              ? 'There is nothing to export yet.'
              : 'There is nothing to export for ${period.label}.',
        );
      }

      if (files.length == 1) {
        final f = files.single;
        await _files.shareFile(
            bytes: f.bytes, fileName: f.fileName, mimeType: f.mimeType);
      } else {
        await _files.shareFiles(files, subject: 'Vehic-Alaga Log export');
      }
      return OperationResult(
        true,
        pdf
            ? 'PDF ready. You can save, print or send it.'
            : 'CSV ready. Open it in Excel or Google Sheets.',
      );
    } on AppException catch (e) {
      return OperationResult(false, e.message);
    } catch (e, st) {
      // Shows the real cause in the Run / Logcat console while testing.
      debugPrint('EXPORT FAILED: $e\n$st');
      return const OperationResult(
          false, 'Something went wrong. Please try again.');
    } finally {
      _setBusy(null);
    }
  }

  /// Exports what the Stats screen shows (one vehicle, one period) as a CSV
  /// or a PDF and opens the share sheet.
  Future<OperationResult> exportStats(
    StatsResult result, {
    required String vehicleName,
    required StatsRange range,
    required bool pdf,
  }) async {
    if (!result.hasCosts && result.kmDriven == null) {
      return const OperationResult(false, 'There are no stats to export yet.');
    }
    _setBusy('Preparing the file...');
    try {
      final safe = vehicleName
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
          .replaceAll(RegExp(r'^-+|-+$'), '');
      final base = 'vehic-alaga-stats-${safe.isEmpty ? 'vehicle' : safe}'
          '-${StatsExport.rangeTag(range)}';
      if (!pdf) {
        final text =
            StatsExport.csv(result, vehicleName: vehicleName, range: range);
        await _files.shareFile(
          bytes: Uint8List.fromList(utf8.encode(text)),
          fileName: '$base.csv',
          mimeType: 'text/csv',
        );
        return const OperationResult(
            true, 'CSV ready. Open it in Excel or Google Sheets.');
      }

      Uint8List? logo;
      PdfFonts? fonts;
      try {
        final regular = await rootBundle.load('assets/fonts/NotoSans-Regular.ttf');
        final bold = await rootBundle.load('assets/fonts/NotoSans-Bold.ttf');
        fonts = PdfFonts(
          regular.buffer.asUint8List(regular.offsetInBytes, regular.lengthInBytes),
          bold.buffer.asUint8List(bold.offsetInBytes, bold.lengthInBytes),
        );
      } catch (_) {
        fonts = null;
      }
      try {
        final asset = await rootBundle.load('assets/images/logo_title.png');
        logo = asset.buffer.asUint8List(asset.offsetInBytes, asset.lengthInBytes);
      } catch (_) {
        logo = null;
      }
      final user = AuthService().currentUser;
      final bytes = await PdfExport.report(
        [StatsExport.pdfSection(result, vehicleName: vehicleName, range: range)],
        exportedBy:
            accountLabel(email: user?.email, displayName: user?.displayName),
        logo: logo,
        fonts: fonts,
        createdAt: DateTime.now(),
      );
      await _files.shareFile(
          bytes: bytes, fileName: '$base.pdf', mimeType: 'application/pdf');
      return const OperationResult(
          true, 'PDF ready. You can save, print or send it.');
    } on AppException catch (e) {
      return OperationResult(false, e.message);
    } catch (e, st) {
      debugPrint('STATS EXPORT FAILED: $e\n$st');
      return const OperationResult(
          false, 'Something went wrong. Please try again.');
    } finally {
      _setBusy(null);
    }
  }

  /// Lets the owner pick a backup file. Returns null if cancelled, and throws
  /// [AppException] when the file is not a valid backup.
  Future<BackupFile?> pickBackup() async {
    final text = await _files.pickText();
    if (text == null) return null;
    try {
      return BackupCodec.decode(text);
    } on BackupFormatException catch (e) {
      throw AppException(e.message);
    }
  }

  /// Adds the backup's data to this account. Throws [AppException] on errors.
  Future<RestoreSummary> restore(BackupFile file) async {
    _setBusy('Restoring...');
    try {
      final plan = await _service.restore(file);
      return RestoreSummary(plan.counts, plan.skipped, plan.duplicates);
    } finally {
      _setBusy(null);
    }
  }
}
