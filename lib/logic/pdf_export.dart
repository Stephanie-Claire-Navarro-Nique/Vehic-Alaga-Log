import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/fuel_log.dart';
import 'backup_codec.dart';
import 'export_tables.dart';
import 'fuel_calculator.dart';

/// The fonts used in a PDF. The built-in PDF font only knows Latin-1, so a
/// Unicode font (Noto Sans) is used for the peso sign and other symbols.
class PdfFonts {
  PdfFonts(Uint8List regular, Uint8List bold)
      : regular = pw.Font.ttf(ByteData.sublistView(regular)),
        bold = pw.Font.ttf(ByteData.sublistView(bold));

  final pw.Font regular;
  final pw.Font bold;
}

/// Builds a PDF report (service history or fuel log). Same data as the CSV
/// export, laid out as a table you can print or show to a buyer or mechanic.
class PdfExport {
  // Colors taken from the app theme (lib/theme/app_theme.dart).
  static const PdfColor _brand = PdfColor.fromInt(0xFF0B778C); // app teal
  static const PdfColor _brandDeep = PdfColor.fromInt(0xFF075566);
  static const PdfColor _green = PdfColor.fromInt(0xFF09B22C); // logo underline
  static const PdfColor _page = PdfColor.fromInt(0xFFFFFCF6); // app background
  static const PdfColor _ink = PdfColor.fromInt(0xFF322E24); // app text
  static const PdfColor _tint = PdfColor.fromInt(0xFFDDF1F5); // section strips
  static const PdfColor _stripe = PdfColor.fromInt(0xFFF0F8FA);
  static const PdfColor _line = PdfColor.fromInt(0xFFB9DCE3);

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

  /// True for the characters Noto Sans can draw: Latin, Greek, Cyrillic,
  /// common punctuation and currency signs (such as the peso sign).
  static bool _inNoto(int r) =>
      r <= 0x52F ||
      (r >= 0x2000 && r <= 0x206F) ||
      (r >= 0x20A0 && r <= 0x20CF);

  /// Like [clean], for use with the Unicode font. Emoji and symbols the font
  /// does not have still become "?".
  static String cleanUnicode(Object? value) {
    final text = (value == null ? '' : value.toString())
        .replaceAll(RegExp(r'[\r\n]+'), ' ')
        .trim();
    final buffer = StringBuffer();
    for (final rune in text.runes) {
      buffer.write(_inNoto(rune) ? String.fromCharCode(rune) : '?');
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

  /// One report section: stats, charts, then the records.
  static PdfSection services(List<BackupDoc> docs, Map<String, String> names,
      {String? subtitle}) {
    final sorted = _newestFirst(docs);
    final total = _sum(sorted, 'cost');
    final months = <String, double>{};
    final often = <String, double>{};
    for (final r in sorted.reversed) {
      _add(months, _month(r.data['date']), r.data['cost']);
      _add(often, '${r.data['serviceName'] ?? ''}', 1);
    }
    return PdfSection(
      title: 'Service history',
      subtitle: subtitle,
      metrics: {
        'Services': '${sorted.length}',
        'Total cost (PHP)': total.toStringAsFixed(2),
        'Average cost (PHP)':
            (sorted.isEmpty ? 0 : total / sorted.length).toStringAsFixed(2),
      },
      charts: {
        'Monthly spending (PHP)': _last(months, 12),
        'Most frequent services': _top(often, 5),
      },
      headers: const ['Vehicle', 'Date', 'Service', 'Odometer (km)', 'Cost (PHP)', 'Shop', 'Note'],
      rows: [
        for (final r in sorted)
          [
            names[r.data['vehicleId']] ?? '',
            _date(r.data['date']),
            '${r.data['serviceName'] ?? ''}',
            _number(r.data['odometer']),
            _money(r.data['cost']),
            '${r.data['shop'] ?? ''}',
            '${r.data['note'] ?? ''}',
          ],
      ],
      widths: const [2, 1.5, 2.4, 1.4, 1.4, 1.7, 2.6],
      rightAligned: const {3, 4},
      totals: const {4},
    );
  }

  static PdfSection fuel(List<BackupDoc> docs, Map<String, String> names,
      {List<BackupDoc> vehicles = const [], String? subtitle}) {
    final sorted = _newestFirst(docs);
    final liters = _sum(sorted, 'liters');
    final cost = _sum(sorted, 'totalCost');
    final months = <String, double>{};
    for (final f in sorted.reversed) {
      _add(months, _month(f.data['date']), f.data['totalCost']);
    }
    final metrics = {
      'Fill-ups': '${sorted.length}',
      'Total liters': liters.toStringAsFixed(2),
      'Total cost (PHP)': cost.toStringAsFixed(2),
      'Average price per liter': (liters > 0 ? cost / liters : 0).toStringAsFixed(2),
    };
    for (final v in vehicles) {
      final reset = v.data['odometerResetAt'];
      final logs = [
        for (final f in sorted)
          if (f.data['vehicleId'] == v.id && f.data['date'] is Timestamp)
            FuelLog(
              vehicleId: v.id,
              date: (f.data['date'] as Timestamp).toDate(),
              odometer: (f.data['odometer'] as num?)?.toInt() ?? 0,
              liters: (f.data['liters'] as num?)?.toDouble() ?? 0,
              pricePerLiter: 0,
              totalCost: 0,
              fullTank: f.data['fullTank'] != false,
            ),
      ];
      final average = FuelCalculator.stats(logs,
              since: reset is Timestamp ? reset.toDate() : null)
          .average;
      if (average != null) {
        metrics['km/L, ${names[v.id] ?? ''}'] = average.toStringAsFixed(1);
      }
    }
    return PdfSection(
      title: 'Fuel log',
      subtitle: subtitle,
      metrics: metrics,
      charts: {'Monthly fuel cost (PHP)': _last(months, 12)},
      headers: const ['Vehicle', 'Date', 'Odometer (km)', 'Liters', 'Price per liter', 'Cost (PHP)', 'Full tank'],
      rows: [
        for (final f in sorted)
          [
            names[f.data['vehicleId']] ?? '',
            _date(f.data['date']),
            _number(f.data['odometer']),
            _number(f.data['liters']),
            _money(f.data['pricePerLiter']),
            _money(f.data['totalCost']),
            f.data['fullTank'] == false ? 'No' : 'Yes',
          ],
      ],
      widths: const [2, 1.5, 1.6, 1.2, 1.5, 1.5, 1.1],
      rightAligned: const {2, 3, 4, 5},
      totals: const {3, 5},
    );
  }

  /// Checks, documents and vehicles, built from their [ExportTable].
  static PdfSection table(ExportTable t, List<BackupDoc> docs,
      {String? subtitle}) {
    final metrics = <String, String>{'Records': '${t.rows.length}'};
    final charts = <String, Map<String, double>>{};
    final counts = <String, double>{};
    if (t.title == 'Checks') {
      metrics['Checks with problems'] = '${t.rows.where((r) => r[5] != '0').length}';
      for (final d in docs) {
        final items = d.data['items'];
        if (items is! List) continue;
        for (final i in items) {
          if (i is Map && i['status'] == 'problem') _add(counts, '${i['label']}', 1);
        }
      }
      charts['Items that fail most'] = _top(counts, 5);
    } else if (t.title == 'Documents') {
      for (final s in const ['Valid', 'Expiring soon', 'Expired']) {
        metrics[s] = '${t.rows.where((r) => r[4] == s).length}';
      }
      final next = t.rows.where((r) => r[4] != 'Expired' && r[3] != '');
      if (next.isNotEmpty) {
        metrics['Next to expire'] = '${next.first[2]} (${next.first[3]})';
      }
    } else {
      for (final r in t.rows) {
        _add(counts, r[1], 1);
      }
      charts['Vehicles by type'] = counts;
    }
    return PdfSection(
      title: t.title,
      subtitle: subtitle,
      metrics: metrics,
      charts: charts,
      headers: t.headers,
      rows: t.rows,
      widths: [for (var i = 0; i < t.headers.length; i++) t.widths[i] ?? 1],
      rightAligned: t.rightAligned,
    );
  }

  /// "10/26" for "2026-10" so month labels fit under a bar.
  static String _shortLabel(String label) {
    final m = RegExp(r'^(\d{4})-(\d{2})$').firstMatch(label);
    return m == null ? label : '${m.group(2)}/${m.group(1)!.substring(2)}';
  }

  /// Short month labels, and long names cut so they fit under a bar.
  static String _barLabel(String label, int maxChars) {
    final short = _shortLabel(label);
    return short.length > maxChars
        ? '${short.substring(0, maxChars > 1 ? maxChars - 1 : 1)}.'
        : short;
  }

  static String _shortValue(double v) {
    if (v >= 1000) return '${(v / 1000).toStringAsFixed(1)}k';
    if (v >= 10) return v.toStringAsFixed(0);
    return v.toStringAsFixed(v % 1 == 0 ? 0 : 1);
  }

  /// The A4 portrait PDF. More than one section adds an overview page.
  /// Layout follows the "daily progress report" template: a framed page on
  /// the app's cream background, a title box, teal section strips, a summary
  /// table beside a bar chart, and a "prepared by" block at the end.
  static Future<Uint8List> report(
    List<PdfSection> sections, {
    List<BackupDoc> vehicles = const [],
    String exportedBy = '',
    Uint8List? logo,
    DateTime? createdAt,
    PdfFonts? fonts,
  }) async {
    final fix = fonts == null ? clean : cleanUnicode;
    final now = createdAt ?? DateTime.now();
    final title = sections.length == 1 ? sections.single.title : 'Complete vehicle report';
    final time = '${_day(now)} ${_two(now.hour)}:${_two(now.minute)}';
    final reportId = 'VAL-${_day(now).replaceAll('-', '')}-'
        '${_two(now.hour)}${_two(now.minute)}${_two(now.second)}';
    final doc = pw.Document(
      title: 'Vehic-Alaga Log - $title',
      theme: fonts == null
          ? null
          : pw.ThemeData.withFont(base: fonts.regular, bold: fonts.bold),
    );

    const margin = 36.0;
    final contentWidth = PdfPageFormat.a4.width - margin * 2;

    // Teal strip with a light tint, like the section headers in the template.
    pw.Widget heading(String text) => pw.Padding(
          padding: const pw.EdgeInsets.only(top: 12, bottom: 6),
          child: pw.Column(children: [
            pw.Container(
              width: contentWidth,
              padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              color: _tint,
              child: pw.Text(fix(text),
                  style: pw.TextStyle(
                      fontSize: 11,
                      color: _brandDeep,
                      fontWeight: pw.FontWeight.bold)),
            ),
            pw.Container(width: contentWidth, height: 1.5, color: _brand),
          ]),
        );

    // Solid teal band for the name of a whole section in a multi-section report.
    pw.Widget band(String text) => pw.Container(
          width: contentWidth,
          padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          color: _brand,
          child: pw.Text(fix(text),
              style: pw.TextStyle(
                  fontSize: 12,
                  color: PdfColors.white,
                  fontWeight: pw.FontWeight.bold)),
        );

    pw.Widget grid(List<String> headers, List<List<String>> rows,
            {List<double>? widths, Set<int> right = const {}}) =>
        pw.TableHelper.fromTextArray(
          headers: [for (final h in headers) fix(h)],
          data: [for (final r in rows) [for (final c in r) fix(c)]],
          border: pw.TableBorder.all(color: _line, width: 0.5),
          headerStyle: pw.TextStyle(
              fontSize: 8, color: PdfColors.white, fontWeight: pw.FontWeight.bold),
          headerDecoration: const pw.BoxDecoration(color: _brand),
          cellStyle: const pw.TextStyle(fontSize: 8, color: _ink),
          rowDecoration: const pw.BoxDecoration(color: PdfColors.white),
          oddRowDecoration: const pw.BoxDecoration(color: _stripe),
          cellAlignments: {
            for (var i = 0; i < headers.length; i++)
              i: right.contains(i)
                  ? pw.Alignment.centerRight
                  : pw.Alignment.centerLeft,
          },
          columnWidths: widths == null
              ? null
              : {for (var i = 0; i < widths.length; i++) i: pw.FlexColumnWidth(widths[i])},
        );

    // A vertical bar chart in a white card, like "Financial Highlights".
    pw.Widget barChart(String chartTitle, Map<String, double> data, double width) {
      final max = data.values.fold(0.0, (a, b) => a > b ? a : b);
      // Each bar gets a fixed slot. (Expanded slots made the PDF library
      // throw when a value or label was wider than its slot.)
      final slot = ((width - 18) / data.length).clamp(10.0, 70.0).toDouble();
      final maxChars = (slot / 3.4).floor();
      return pw.Container(
        padding: const pw.EdgeInsets.all(8),
        decoration: pw.BoxDecoration(
          color: PdfColors.white,
          border: pw.Border.all(color: _line, width: 0.75),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            pw.Text(fix(chartTitle),
                style: pw.TextStyle(
                    fontSize: 9, color: _brandDeep, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 8),
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              mainAxisAlignment: pw.MainAxisAlignment.center,
              children: [
                for (final e in data.entries)
                  pw.SizedBox(
                    width: slot,
                    child: pw.Column(
                      mainAxisSize: pw.MainAxisSize.min,
                      children: [
                        pw.Text(_shortValue(e.value),
                            style: const pw.TextStyle(fontSize: 7, color: _ink)),
                        pw.SizedBox(height: 2),
                        pw.Container(
                          width: 14,
                          height: max > 0 ? 80 * e.value / max : 0,
                          color: _brand,
                        ),
                        pw.Container(height: 0.75, color: _brandDeep),
                        pw.SizedBox(height: 3),
                        pw.Text(fix(_barLabel(e.key, maxChars)),
                            style: const pw.TextStyle(fontSize: 6.5, color: _ink)),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      );
    }

    final summaryWidth = (contentWidth - 12) * 5 / 11 - 0.5;
    final chartWidth = (contentWidth - 12) * 6 / 11 - 0.5;

    List<pw.Widget> body(PdfSection s) {
      final charts = [
        for (final c in s.charts.entries)
          if (c.value.isNotEmpty) c,
      ];
      final summary = grid(const ['Measure', 'Value'],
          [for (final e in s.metrics.entries) [e.key, e.value]]);
      final out = <pw.Widget>[
        if (sections.length > 1) band(s.title.toUpperCase()),
        if (s.subtitle != null)
          pw.Padding(
            padding: const pw.EdgeInsets.only(top: 4),
            child: pw.Text(fix(s.subtitle),
                style: const pw.TextStyle(fontSize: 9, color: _ink)),
          ),
        heading('Summary'),
        // The summary table sits beside the first chart, as in the template.
        if (charts.isEmpty)
          summary
        else
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              // Fixed widths, not Expanded: with Expanded the PDF library
              // throws a layout error when the table is wider than its share.
              pw.SizedBox(width: summaryWidth, child: summary),
              pw.SizedBox(width: 12),
              pw.SizedBox(
                  width: chartWidth,
                  child: barChart(
                      charts.first.key, charts.first.value, chartWidth)),
            ],
          ),
      ];
      for (final c in charts.skip(1)) {
        out
          ..add(pw.SizedBox(height: 10))
          ..add(barChart(c.key, c.value, contentWidth));
      }
      if (s.rows.isEmpty) return out..add(heading('No records yet.'));

      // Reports with a Vehicle column are grouped, one table per vehicle.
      if (s.headers.first != 'Vehicle') {
        return out
          ..add(heading('Records'))
          ..add(grid(s.headers, s.rows, widths: s.widths, right: s.rightAligned));
      }
      final groups = <String, List<List<String>>>{};
      for (final r in s.rows) {
        groups.putIfAbsent(r.first, () => []).add(r.sublist(1));
      }
      for (final g in groups.entries) {
        out
          ..add(heading('Records: ${g.key}'))
          ..add(grid(s.headers.sublist(1), g.value,
              widths: s.widths.sublist(1),
              right: {for (final i in s.rightAligned) i - 1}));
        if (s.totals.isNotEmpty) {
          final text = [
            for (final i in s.totals)
              '${s.headers[i]}: '
                  '${g.value.fold(0.0, (a, r) => a + (double.tryParse(r[i - 1]) ?? 0)).toStringAsFixed(2)}',
          ].join('   |   ');
          out.add(pw.Padding(
            padding: const pw.EdgeInsets.only(top: 4),
            child: pw.Align(
                alignment: pw.Alignment.centerRight,
                child: pw.Text(fix('Subtotal   $text'),
                    style: pw.TextStyle(
                        fontSize: 9,
                        color: _brandDeep,
                        fontWeight: pw.FontWeight.bold))),
          ));
        }
      }
      return out;
    }

    pw.Widget? image;
    if (logo != null) {
      try {
        image = pw.Image(pw.MemoryImage(logo), height: 48);
      } catch (_) {
        image = null; // a bad image should not stop the export
      }
    }

    final overview = StringBuffer(
        'This ${title.toLowerCase()} was exported from Vehic-Alaga Log');
    if (exportedBy.isNotEmpty) overview.write(' by $exportedBy');
    overview.write(' on $time.');
    if (sections.length == 1 && sections.single.subtitle != null) {
      overview.write(' Period: ${sections.single.subtitle}.');
    }

    // Count tiles under the overview sentence.
    final tiles = <MapEntry<String, String>>[
      MapEntry(sections.length == 1 ? 'Report' : 'Reports', '${sections.length}'),
      MapEntry('Records', '${sections.fold<int>(0, (a, s) => a + s.rows.length)}'),
      if (vehicles.isNotEmpty) MapEntry('Vehicles', '${vehicles.length}'),
    ];
    const tileGap = 8.0;
    final tileWidth =
        (contentWidth - tileGap * (tiles.length - 1)) / tiles.length - 0.5;

    doc.addPage(pw.MultiPage(
      maxPages: 500,
      pageTheme: pw.PageTheme(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(margin),
        // Cream page like the app background, with a thin teal frame.
        buildBackground: (ctx) => pw.FullPage(
          ignoreMargins: true,
          child: pw.Stack(
            fit: pw.StackFit.expand,
            children: [
              pw.Container(color: _page),
              pw.Padding(
                padding: const pw.EdgeInsets.all(18),
                child: pw.Container(
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(color: _brand, width: 1),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      footer: (ctx) => pw.Column(
        children: [
          pw.Container(width: contentWidth, height: 1, color: _brand),
          pw.SizedBox(height: 4),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text('Vehic-Alaga Log  |  Sakay ko. Alaga ko.  |  $reportId',
                  style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
              pw.Text('Page ${ctx.pageNumber} of ${ctx.pagesCount}',
                  style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
            ],
          ),
        ],
      ),
      build: (ctx) => [
        // Top: logo on the left, report ID and date on the right.
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            image ??
                pw.Text('Vehic-Alaga Log',
                    style: pw.TextStyle(
                        fontSize: 16, color: _brand, fontWeight: pw.FontWeight.bold)),
            pw.Spacer(),
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Text(reportId,
                    style: pw.TextStyle(
                        fontSize: 8, color: _brandDeep, fontWeight: pw.FontWeight.bold)),
                pw.Text(time,
                    style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
              ],
            ),
          ],
        ),
        pw.SizedBox(height: 8),
        pw.Container(width: contentWidth, height: 2, color: _brand),
        pw.Container(width: contentWidth, height: 1.5, color: _green),
        pw.SizedBox(height: 10),
        // The title box.
        pw.Container(
          width: contentWidth,
          padding: const pw.EdgeInsets.symmetric(vertical: 12),
          decoration: pw.BoxDecoration(
            color: PdfColors.white,
            border: pw.Border.all(color: _brand, width: 1),
          ),
          child: pw.Center(
            child: pw.Text(fix(title),
                style: pw.TextStyle(
                    fontSize: 20, color: _brandDeep, fontWeight: pw.FontWeight.bold)),
          ),
        ),
        heading('Overview'),
        pw.Container(
          width: contentWidth,
          padding: const pw.EdgeInsets.all(10),
          decoration: pw.BoxDecoration(
            color: PdfColors.white,
            border: pw.Border.all(color: _line, width: 0.75),
          ),
          child: pw.Text(fix(overview.toString()),
              style: const pw.TextStyle(fontSize: 10, color: _ink, lineSpacing: 3)),
        ),
        pw.SizedBox(height: 8),
        pw.Row(children: [
          for (var i = 0; i < tiles.length; i++) ...[
            if (i > 0) pw.SizedBox(width: tileGap),
            pw.SizedBox(
              width: tileWidth,
              child: pw.Container(
                padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: pw.BoxDecoration(
                  color: _tint,
                  border: pw.Border.all(color: _line, width: 0.75),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(tiles[i].value,
                        style: pw.TextStyle(
                            fontSize: 16,
                            color: _brandDeep,
                            fontWeight: pw.FontWeight.bold)),
                    pw.Text(fix(tiles[i].key),
                        style: const pw.TextStyle(fontSize: 8, color: _ink)),
                  ],
                ),
              ),
            ),
          ],
        ]),
        if (vehicles.isNotEmpty) ...[
          heading('Vehicle information'),
          grid(const ['Name', 'Type', 'Make / Model', 'Year', 'Plate', 'Odometer (km)'], [
            for (final v in vehicles)
              [
                '${v.data['vehic_name'] ?? ''}',
                '${v.data['type'] ?? ''}',
                '${v.data['make'] ?? ''} ${v.data['model'] ?? ''}',
                '${v.data['year'] ?? ''}',
                '${v.data['plate'] ?? ''}',
                '${v.data['odometer'] ?? ''}',
              ],
          ]),
        ],
        if (sections.length == 1)
          ...body(sections.single)
        else ...[
          heading('Contents'),
          grid(const ['Section', 'Records'],
              [for (final s in sections) [s.title, '${s.rows.length}']]),
          for (final s in sections) ...[pw.NewPage(), ...body(s)],
        ],
        // Closing block, like "For further inquiries please contact".
        heading('Prepared by'),
        pw.Text(fix(exportedBy.isEmpty ? 'Not specified' : exportedBy),
            style: pw.TextStyle(
                fontSize: 10, color: _ink, fontWeight: pw.FontWeight.bold)),
        pw.Text('Vehic-Alaga Log  |  Sakay ko. Alaga ko.',
            style: const pw.TextStyle(fontSize: 9, color: _ink)),
        pw.Text('Exported $time',
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
      ],
    ));
    return doc.save();
  }

  static String _month(dynamic v) => _date(v).isEmpty ? '' : _date(v).substring(0, 7);

  static void _add(Map<String, double> map, String key, dynamic value) {
    if (key.isNotEmpty && value is num) map[key] = (map[key] ?? 0) + value;
  }

  static Map<String, double> _last(Map<String, double> map, int n) =>
      Map.fromEntries(map.entries.skip(map.length > n ? map.length - n : 0));

  static Map<String, double> _top(Map<String, double> map, int n) =>
      Map.fromEntries(
          (map.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).take(n));
}

/// The content of one section of a PDF report.
class PdfSection {
  const PdfSection({
    required this.title,
    required this.headers,
    required this.rows,
    required this.widths,
    required this.metrics,
    this.charts = const {},
    this.rightAligned = const {},
    this.totals = const {},
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final List<String> headers;
  final List<List<String>> rows;
  final List<double> widths;
  final Set<int> rightAligned;
  final Set<int> totals; // columns that get a subtotal per vehicle
  final Map<String, String> metrics;
  final Map<String, Map<String, double>> charts;
}