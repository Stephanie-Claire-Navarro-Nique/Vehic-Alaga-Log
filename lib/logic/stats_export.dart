import 'export_tables.dart';
import 'pdf_export.dart';
import 'stats_calculator.dart';

/// Turns a [StatsResult] (what the Stats screen shows) into a CSV or PDF
/// report. Plain Dart, easy to test.
class StatsExport {
  static String _two(int n) => n.toString().padLeft(2, '0');
  static String _month(DateTime m) => '${m.year}-${_two(m.month)}';
  static String _money(double v) => v.toStringAsFixed(2);

  static String rangeLabel(StatsRange range) {
    switch (range) {
      case StatsRange.month:
        return 'This month';
      case StatsRange.threeMonths:
        return 'The last 3 months';
      case StatsRange.year:
        return 'The last 12 months';
    }
  }

  /// File name part, for example `3-months`.
  static String rangeTag(StatsRange range) {
    switch (range) {
      case StatsRange.month:
        return 'month';
      case StatsRange.threeMonths:
        return '3-months';
      case StatsRange.year:
        return 'year';
    }
  }

  /// The rows shown on the Stats screen: totals, months, categories.
  static ExportTable table(StatsResult r, {required String vehicleName}) {
    final perKm = r.perKm;
    final rows = <List<String>>[
      ['Summary', 'Total cost', _money(r.total), ''],
      ['Summary', 'Fuel', _money(r.fuelTotal), ''],
      ['Summary', 'Services', _money(r.serviceTotal), ''],
      [
        'Summary',
        'Distance driven (km)',
        r.kmDriven == null ? '' : '${r.kmDriven}',
        r.kmDriven == null ? 'Needs 2 odometer readings in this period' : '',
      ],
      ['Summary', 'Cost per km', perKm == null ? '' : _money(perKm), ''],
      for (final m in r.months)
        [
          'Monthly cost',
          _month(m.month),
          _money(m.total),
          'Fuel ${_money(m.fuel)}, Services ${_money(m.service)}',
        ],
      for (final c in r.categories)
        [
          'By category',
          c.name,
          _money(c.amount),
          r.total > 0
              ? '${(c.amount / r.total * 100).toStringAsFixed(1)}%'
              : '',
        ],
    ];
    return ExportTable(
      title: 'Stats',
      headers: const ['Section', 'Item', 'Amount (PHP)', 'Detail'],
      rows: rows,
      rightAligned: const {2},
      widths: const {0: 1.6, 1: 2.6, 2: 1.6, 3: 3.2},
      summary: '$vehicleName  |  Total: ${_money(r.total)}',
    );
  }

  /// CSV text with the vehicle and period on the first two lines.
  static String csv(StatsResult r,
      {required String vehicleName, required StatsRange range}) {
    String cell(String v) => (v.contains(',') || v.contains('"'))
        ? '"${v.replaceAll('"', '""')}"'
        : v;
    String line(List<String> c) => c.map(cell).join(',');
    final t = table(r, vehicleName: vehicleName);
    return '\uFEFF${[
      line(['Vehicle', vehicleName]),
      line(['Period', rangeLabel(range)]),
      line(t.headers),
      for (final row in t.rows) line(row),
    ].join('\n')}\n';
  }

  /// One PDF section for [PdfExport.report].
  static PdfSection pdfSection(StatsResult r,
      {required String vehicleName, required StatsRange range}) {
    final t = table(r, vehicleName: vehicleName);
    final perKm = r.perKm;
    return PdfSection(
      title: 'Stats',
      subtitle: '$vehicleName  |  ${rangeLabel(range)}',
      metrics: {
        'Total cost (PHP)': _money(r.total),
        'Fuel (PHP)': _money(r.fuelTotal),
        'Services (PHP)': _money(r.serviceTotal),
        'Distance driven': r.kmDriven == null ? '-' : '${r.kmDriven} km',
        'Cost per km (PHP)': perKm == null ? '-' : _money(perKm),
      },
      charts: {
        if (r.months.length > 1)
          'Monthly cost (PHP)': {
            for (final m in r.months) _month(m.month): m.total,
          },
        'By category (PHP)': {
          for (final c in r.categories) c.name: c.amount,
        },
      },
      headers: t.headers,
      rows: t.rows,
      widths: [for (var i = 0; i < t.headers.length; i++) t.widths[i] ?? 1],
      rightAligned: t.rightAligned,
    );
  }
}
