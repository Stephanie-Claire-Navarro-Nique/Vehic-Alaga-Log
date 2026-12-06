import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show ChangeNotifier;
import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';

import '../logic/backup_codec.dart';
import '../logic/csv_export.dart';
import '../logic/pdf_export.dart';
import '../services/auth_service.dart';
import '../services/backup_file_service.dart';
import '../services/backup_service.dart';
import '../utils/app_exception.dart';
import '../utils/operation_result.dart';

enum CsvKind { services, fuel }

/// What a restore added.
class RestoreSummary {
  const RestoreSummary(this.counts, this.skipped);
  final Map<String, int> counts;
  final int skipped;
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

  /// A CSV file of all service history, or of all fuel entries.
  Future<OperationResult> exportCsv(CsvKind kind) async {
    _setBusy('Preparing the file...');
    try {
      final isServices = kind == CsvKind.services;
      final data = await _service
          .read(['vehicles', isServices ? 'service_records' : 'fuel_logs']);
      final names = CsvExport.vehicleNames(data['vehicles'] ?? const []);
      final text = isServices
          ? CsvExport.services(data['service_records'] ?? const [], names)
          : CsvExport.fuel(data['fuel_logs'] ?? const [], names);

      await _files.shareFile(
        bytes: Uint8List.fromList(utf8.encode(text)),
        fileName: 'vehic-alaga-${isServices ? 'services' : 'fuel'}-${_stamp()}.csv',
        mimeType: 'text/csv',
        subject: isServices ? 'Service history' : 'Fuel log',
      );
      return const OperationResult(
          true, 'CSV file ready. Open it in Excel or Google Sheets.');
    } on AppException catch (e) {
      return OperationResult(false, e.message);
    } catch (_) {
      return const OperationResult(
          false, 'Something went wrong. Please try again.');
    } finally {
      _setBusy(null);
    }
  }

  /// A PDF report of all service history, or of all fuel entries.
  Future<OperationResult> exportPdf(CsvKind kind) async {
    _setBusy('Preparing the file...');
    try {
      final isServices = kind == CsvKind.services;
      final data = await _service
          .read(['vehicles', isServices ? 'service_records' : 'fuel_logs']);
      final names = CsvExport.vehicleNames(data['vehicles'] ?? const []);

      Uint8List? logo;
      try {
        final asset = await rootBundle.load('assets/images/logo_title.png');
        logo = asset.buffer.asUint8List(asset.offsetInBytes, asset.lengthInBytes);
      } catch (_) {
        logo = null; // the report still works without the logo
      }

      final bytes = isServices
          ? await PdfExport.services(
              data['service_records'] ?? const [], names, logo: logo)
          : await PdfExport.fuel(data['fuel_logs'] ?? const [], names,
              logo: logo);

      await _files.shareFile(
        bytes: bytes,
        fileName: 'vehic-alaga-${isServices ? 'services' : 'fuel'}-${_stamp()}.pdf',
        mimeType: 'application/pdf',
        subject: isServices ? 'Service history' : 'Fuel log',
      );
      return const OperationResult(
          true, 'PDF file ready. You can save, print or send it.');
    } on AppException catch (e) {
      return OperationResult(false, e.message);
    } catch (_) {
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
      return RestoreSummary(plan.counts, plan.skipped);
    } finally {
      _setBusy(null);
    }
  }
}
