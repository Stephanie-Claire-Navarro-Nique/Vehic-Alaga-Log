import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;

import 'backup_codec.dart';
import 'export_tables.dart';

/// Builds CSV text (opens in Excel or Google Sheets). Plain Dart, easy to test.
class CsvExport {
  /// Quotes a value when it has a comma, a quote or a line break.
  static String cell(Object? value) {
    final text = value == null ? '' : value.toString();
    final needsQuotes = text.contains(',') ||
        text.contains('"') ||
        text.contains('\n') ||
        text.contains('\r');
    return needsQuotes ? '"${text.replaceAll('"', '""')}"' : text;
  }

  static String line(List<Object?> cells) => cells.map(cell).join(',');

  static String _date(dynamic value) {
    if (value is! Timestamp) return '';
    final d = value.toDate();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${d.year.toString().padLeft(4, '0')}-${two(d.month)}-${two(d.day)}';
  }

  static String _money(dynamic value) =>
      value is num ? value.toStringAsFixed(2) : '';

  static String _number(dynamic value) => value is num ? value.toString() : '';

  /// vehicle id -> the vehicle's name.
  static Map<String, String> vehicleNames(List<BackupDoc> vehicles) {
    return {
      for (final v in vehicles)
        v.id: ((v.data['vehic_name'] ??
                    v.data['name'] ??
                    '') as Object)
                .toString(),
    };
  }

  static List<BackupDoc> _newestFirst(List<BackupDoc> docs, String dateField) {
    final sorted = [...docs];
    sorted.sort((a, b) {
      final x = a.data[dateField];
      final y = b.data[dateField];
      if (x is Timestamp && y is Timestamp) return y.compareTo(x);
      return 0;
    });
    return sorted;
  }

  static String services(List<BackupDoc> records, Map<String, String> names) {
    final rows = <String>[
      line(['Vehicle', 'Date', 'Service', 'Odometer (km)', 'Cost', 'Shop', 'Note']),
      for (final r in _newestFirst(records, 'date'))
        line([
          names[r.data['vehicleId']] ?? '',
          _date(r.data['date']),
          r.data['serviceName'] ?? '',
          _number(r.data['odometer']),
          _money(r.data['cost']),
          r.data['shop'] ?? '',
          r.data['note'] ?? '',
        ]),
    ];
    return '\uFEFF${rows.join('\n')}\n';
  }

  static String fuel(List<BackupDoc> logs, Map<String, String> names) {
    final rows = <String>[
      line([
        'Vehicle',
        'Date',
        'Odometer (km)',
        'Liters',
        'Price per liter',
        'Total cost',
        'Full tank',
      ]),
      for (final f in _newestFirst(logs, 'date'))
        line([
          names[f.data['vehicleId']] ?? '',
          _date(f.data['date']),
          _number(f.data['odometer']),
          _number(f.data['liters']),
          _money(f.data['pricePerLiter']),
          _money(f.data['totalCost']),
          f.data['fullTank'] == false ? 'No' : 'Yes',
        ]),
    ];
    return '\uFEFF${rows.join('\n')}\n';
  }

  /// Any report built as an [ExportTable].
  static String fromTable(ExportTable table) {
    final rows = <String>[
      line(table.headers),
      for (final r in table.rows) line(r),
    ];
    return '\uFEFF${rows.join('\n')}\n';
  }

  static String checks(List<BackupDoc> sessions, Map<String, String> names) =>
      fromTable(ExportTables.checks(sessions, names));

  static String vehicles(List<BackupDoc> vehicles) =>
      fromTable(ExportTables.vehicles(vehicles));

  static String documents(List<BackupDoc> documents, Map<String, String> names,
          {required DateTime today}) =>
      fromTable(ExportTables.documents(documents, names, today: today));
}
