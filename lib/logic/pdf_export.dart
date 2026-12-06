import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'backup_codec.dart';

/// Builds a PDF report (service history or fuel log). Same data as the CSV
/// export, laid out as a table you can print or show to a buyer or mechanic.
class PdfExport {
  static const PdfColor _brand = PdfColor.fromInt(0xFF1E6F5C);
  static const PdfColor _stripe = PdfColor.fromInt(0xFFF1F5F4);

  /// The built-in PDF font only knows Latin-1 letters, so anything else
  /// (emoji, special symbols) becomes "?" instead of breaking the file.
  static String clean(Object? value) {
    final text = (value == null ? '' : value.toString())
        .replaceAll(RegExp(r'[\r\n]+'), ' ')
        .trim();
    final buffer = StringBuffer();
    for (final rune in text.runes) {
      buffer.write(rune <= 255 ? String.fromCharCode(rune) : '?');
    }
    return buffer.toString();
  }

  static String _two(int n) => n.toString().padLeft(2, '0');

  static String _day(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${_two(d.month)}-${_two(d.day)}';

  static String _date(dynamic value) =>
      value is Timestamp ? _day(value.toDate()) : '';

  static String _money(dynamic value) =>
      value is num ? value.toStringAsFixed(2) : '';

  static String _number(dynamic value) => value is num ? value.toString() : '';

  static double _sum(List<BackupDoc> docs, String field) {
    var total = 0.0;
    for (final d in docs) {
      final v = d.data[field];
      if (v is num) total += v;
    }
    return total;
  }

  static List<BackupDoc> _newestFirst(List<BackupDoc> docs) {
    final sorted = [...docs];
    sorted.sort((a, b) {
      final x = a.data['date'];
      final y = b.data['date'];
      if (x is Timestamp && y is Timestamp) return y.compareTo(x);
      return 0;
    });
    return sorted;
  }

  /// Service history PDF, newest service first.
  static Future<Uint8List> services(
    List<BackupDoc> records,
    Map<String, String> names, {
    Uint8List? logo,
    DateTime? createdAt,
  }) {
    final sorted = _newestFirst(records);
    return _build(
      title: 'Service history',
      headers: const [
        'Vehicle',
        'Date',
        'Service',
        'Odometer (km)',
        'Cost',
        'Shop',
        'Note',
      ],
      rows: [
        for (final r in sorted)
          [
            clean(names[r.data['vehicleId']]),
            _date(r.data['date']),
            clean(r.data['serviceName']),
            _number(r.data['odometer']),
            _money(r.data['cost']),
            clean(r.data['shop']),
            clean(r.data['note']),
          ],
      ],
      rightAligned: const {3, 4},
      widths: const {
        0: 2,
        1: 1.4,
        2: 2.4,
        3: 1.5,
        4: 1.2,
        5: 1.8,
        6: 3,
      },
      summary: '${sorted.length} service${sorted.length == 1 ? '' : 's'}'
          '  |  Total cost: ${_sum(sorted, 'cost').toStringAsFixed(2)}',
      logo: logo,
      createdAt: createdAt ?? DateTime.now(),
    );
  }

  /// Fuel log PDF, newest fill-up first.
  static Future<Uint8List> fuel(
    List<BackupDoc> logs,
    Map<String, String> names, {
    Uint8List? logo,
    DateTime? createdAt,
  }) {
    final sorted = _newestFirst(logs);
    return _build(
      title: 'Fuel log',
      headers: const [
        'Vehicle',
        'Date',
        'Odometer (km)',
        'Liters',
        'Price per liter',
        'Total cost',
        'Full tank',
      ],
      rows: [
        for (final f in sorted)
          [
            clean(names[f.data['vehicleId']]),
            _date(f.data['date']),
            _number(f.data['odometer']),
            _number(f.data['liters']),
            _money(f.data['pricePerLiter']),
            _money(f.data['totalCost']),
            f.data['fullTank'] == false ? 'No' : 'Yes',
          ],
      ],
      rightAligned: const {2, 3, 4, 5},
      widths: const {
        0: 2.4,
        1: 1.4,
        2: 1.6,
        3: 1.2,
        4: 1.6,
        5: 1.5,
        6: 1.1,
      },
      summary: '${sorted.length} fill-up${sorted.length == 1 ? '' : 's'}'
          '  |  Total liters: ${_sum(sorted, 'liters').toStringAsFixed(2)}'
          '  |  Total cost: ${_sum(sorted, 'totalCost').toStringAsFixed(2)}',
      logo: logo,
      createdAt: createdAt ?? DateTime.now(),
    );
  }

  static Future<Uint8List> _build({
    required String title,
    required List<String> headers,
    required List<List<String>> rows,
    required Set<int> rightAligned,
    required Map<int, double> widths,
    required String summary,
    required Uint8List? logo,
    required DateTime createdAt,
  }) async {
    final doc = pw.Document(title: 'Vehic-Alaga Log - $title');

    pw.Widget? logoWidget;
    if (logo != null) {
      try {
        logoWidget = pw.Image(pw.MemoryImage(logo), height: 64);
      } catch (_) {
        logoWidget = null; // a bad image should not stop the export
      }
    }

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(32),
        footer: (ctx) => pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Text(
            'Page ${ctx.pageNumber} of ${ctx.pagesCount}',
            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
          ),
        ),
        build: (ctx) => [
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              if (logoWidget != null)
                logoWidget
              else
                pw.Text(
                  'Vehic-Alaga Log',
                  style: pw.TextStyle(
                    fontSize: 16,
                    color: _brand,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text(
                    title,
                    style: pw.TextStyle(
                      fontSize: 22,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.Text(
                    'Made on ${_day(createdAt)}',
                    style: const pw.TextStyle(
                      fontSize: 9,
                      color: PdfColors.grey700,
                    ),
                  ),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 14),
          if (rows.isEmpty)
            pw.Text('No records yet.')
          else
            pw.TableHelper.fromTextArray(
              headers: headers,
              data: rows,
              headerStyle: pw.TextStyle(
                fontSize: 9,
                color: PdfColors.white,
                fontWeight: pw.FontWeight.bold,
              ),
              headerDecoration: const pw.BoxDecoration(color: _brand),
              cellStyle: const pw.TextStyle(fontSize: 9),
              cellPadding:
                  const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
              oddRowDecoration: const pw.BoxDecoration(color: _stripe),
              cellAlignments: {
                for (var i = 0; i < headers.length; i++)
                  i: rightAligned.contains(i)
                      ? pw.Alignment.centerRight
                      : pw.Alignment.centerLeft,
              },
              columnWidths: {
                for (final e in widths.entries) e.key: pw.FlexColumnWidth(e.value),
              },
            ),
          pw.SizedBox(height: 12),
          pw.Text(
            summary,
            style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
          ),
        ],
      ),
    );

    return doc.save();
  }
}
