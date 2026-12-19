import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;

import 'backup_codec.dart';
import 'document_status.dart';

/// A report as plain text cells. The CSV and the PDF are both made from it.
class ExportTable {
  const ExportTable({
    required this.title,
    required this.headers,
    required this.rows,
    required this.summary,
    this.rightAligned = const {},
    this.widths = const {},
  });

  final String title;
  final List<String> headers;
  final List<List<String>> rows;
  final String summary;
  final Set<int> rightAligned;
  final Map<int, double> widths;
}

/// Builds the Checks, Vehicles and Documents reports.
class ExportTables {
  static String _two(int n) => n.toString().padLeft(2, '0');

  static String _date(dynamic value) {
    if (value is! Timestamp) return '';
    final d = value.toDate();
    return '${d.year.toString().padLeft(4, '0')}-${_two(d.month)}-${_two(d.day)}';
  }

  static String _text(dynamic v) => v == null ? '' : v.toString();

  static String _plural(int n, String one, String many) =>
      '$n ${n == 1 ? one : many}';

  static List<BackupDoc> _sorted(
      List<BackupDoc> docs, String field, {required bool newestFirst}) {
    final out = [...docs];
    out.sort((a, b) {
      final x = a.data[field];
      final y = b.data[field];
      if (x is Timestamp && y is Timestamp) {
        return newestFirst ? y.compareTo(x) : x.compareTo(y);
      }
      return 0;
    });
    return out;
  }

  /// One row per check done, newest first.
  static ExportTable checks(List<BackupDoc> sessions, Map<String, String> names) {
    var problems = 0;
    final rows = <List<String>>[];
    for (final s in _sorted(sessions, 'date', newestFirst: true)) {
      final raw = s.data['items'];
      final items = raw is List
          ? [for (final e in raw) if (e is Map) Map<String, dynamic>.from(e)]
          : <Map<String, dynamic>>[];
      var checked = 0, ok = 0, problem = 0, open = 0;
      final details = <String>[];
      for (final i in items) {
        final status = i['status'];
        if (status == 'ok') {
          checked++;
          ok++;
        } else if (status == 'problem') {
          checked++;
          problem++;
          final fixed = i['fixed'] == true;
          if (!fixed) open++;
          final note = _text(i['note']).trim();
          details.add('${_text(i['label'])}'
              '${note.isEmpty ? '' : ': $note'}'
              '${fixed ? ' (fixed)' : ''}');
        }
      }
      problems += problem;
      rows.add([
        names[s.data['vehicleId']] ?? '',
        _date(s.data['date']),
        _text(s.data['checklist']),
        '$checked of ${items.length}',
        '$ok',
        '$problem',
        '$open',
        details.join('; '),
      ]);
    }
    return ExportTable(
      title: 'Checks',
      headers: const [
        'Vehicle', 'Date', 'Checklist', 'Checked', 'OK', 'Problems',
        'Open problems', 'Problem details',
      ],
      rows: rows,
      rightAligned: const {4, 5, 6},
      widths: const {0: 2, 1: 1.4, 2: 1.6, 3: 1.3, 4: 0.8, 5: 1.1, 6: 1.4, 7: 4},
      summary: '${_plural(rows.length, 'check', 'checks')}'
          '  |  Problems found: $problems',
    );
  }

  /// One row per vehicle, by name.
  static ExportTable vehicles(List<BackupDoc> vehicles) {
    final sorted = [...vehicles]..sort((a, b) => _text(a.data['vehic_name'])
        .toLowerCase()
        .compareTo(_text(b.data['vehic_name']).toLowerCase()));
    return ExportTable(
      title: 'Vehicles',
      headers: const [
        'Name', 'Type', 'Make / Brand', 'Model', 'Year', 'Plate',
        'Odometer (km)', 'Archived',
      ],
      rows: [
        for (final v in sorted)
          [
            _text(v.data['vehic_name']),
            _text(v.data['type']),
            _text(v.data['make']),
            _text(v.data['model']),
            v.data['year'] is num ? '${v.data['year']}' : '',
            _text(v.data['plate']),
            v.data['odometer'] is num ? '${v.data['odometer']}' : '',
            v.data['isArchived'] == true ? 'Yes' : 'No',
          ],
      ],
      rightAligned: const {4, 6},
      widths: const {0: 2.2, 1: 1.4, 2: 1.8, 3: 1.8, 4: 0.9, 5: 1.4, 6: 1.5, 7: 1.1},
      summary: _plural(sorted.length, 'vehicle', 'vehicles'),
    );
  }

  /// One row per document, the ones expiring first at the top.
  static ExportTable documents(
    List<BackupDoc> documents,
    Map<String, String> names, {
    required DateTime today,
  }) {
    var expired = 0, soon = 0;
    final rows = <List<String>>[];
    for (final d in _sorted(documents, 'expiresOn', newestFirst: false)) {
      final raw = d.data['expiresOn'];
      var status = '';
      if (raw is Timestamp) {
        final s = documentStatus(expiresOn: raw.toDate(), today: today).status;
        if (s == DocStatus.expired) {
          status = 'Expired';
          expired++;
        } else if (s == DocStatus.soon) {
          status = 'Expiring soon';
          soon++;
        } else {
          status = 'Valid';
        }
      }
      rows.add([
        d.data['type'] == 'License'
            ? 'All vehicles'
            : names[d.data['vehicleId']] ?? '',
        _text(d.data['type']),
        _text(d.data['title']),
        _date(raw),
        status,
        _text(d.data['note']),
      ]);
    }
    return ExportTable(
      title: 'Documents',
      headers: const ['Vehicle', 'Type', 'Title', 'Expires on', 'Status', 'Note'],
      rows: rows,
      widths: const {0: 2, 1: 1.5, 2: 2.2, 3: 1.4, 4: 1.5, 5: 3},
      summary: '${_plural(rows.length, 'document', 'documents')}'
          '  |  Expired: $expired  |  Expiring soon: $soon',
    );
  }
}
