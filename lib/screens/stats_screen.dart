import 'dart:math' as math;

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../controllers/backup_controller.dart';
import '../controllers/fuel_controller.dart';
import '../controllers/service_controller.dart';
import '../controllers/vehicle_controller.dart';
import '../logic/fuel_calculator.dart';
import '../logic/stats_calculator.dart';
import '../utils/formatters.dart';
import '../widgets/empty_state.dart';
import '../widgets/tire_loader.dart';
import '../widgets/vehicle_switcher.dart';

/// VIEW (READ): what the active vehicle costs, by period and by category.
class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  StatsRange _range = StatsRange.threeMonths;
  final BackupController _backup = BackupController();
  bool _exporting = false;

  @override
  void dispose() {
    _backup.dispose();
    super.dispose();
  }

  Future<void> _export(StatsResult result, String vehicleName,
      {required bool pdf}) async {
    setState(() => _exporting = true);
    final done = await _backup.exportStats(result,
        vehicleName: vehicleName, range: _range, pdf: pdf);
    if (!mounted) return;
    setState(() => _exporting = false);
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(done.message)));
  }

  static const _labels = {
    StatsRange.month: 'Month',
    StatsRange.threeMonths: '3 months',
    StatsRange.year: 'Year',
  };

  String _periodText(StatsRange range) {
    switch (range) {
      case StatsRange.month:
        return 'This month';
      case StatsRange.threeMonths:
        return 'The last 3 months';
      case StatsRange.year:
        return 'The last 12 months';
    }
  }

  String _trendText(FuelStats s) {
    final last = s.last;
    if (last == null) return 'Needs two full tanks to work out km/L.';
    final previous = s.previous;
    if (previous == null) return '${last.toStringAsFixed(1)} km/L so far';
    final diff = last - previous;
    final word = diff.abs() < 0.05
        ? 'steady'
        : diff > 0
            ? 'improving'
            : 'dropping';
    return '${previous.toStringAsFixed(1)} → ${last.toStringAsFixed(1)}, $word';
  }

  @override
  Widget build(BuildContext context) {
    final vehicle = context.watch<VehicleController>().active;
    final fuel = context.watch<FuelController>();
    final services = context.watch<ServiceController>();
    final theme = Theme.of(context);

    Widget body;
    StatsResult? exportable;
    if (vehicle == null) {
      body = const EmptyState(
        icon: Icons.two_wheeler,
        title: 'Add a vehicle first',
        message: 'Stats are worked out from the services and fuel of a vehicle.',
      );
    } else if (fuel.isLoading || services.isLoading) {
      body = const Center(child: TireLoader());
    } else if (!fuel.hasAny && !services.hasAnyRecords) {
      body = const EmptyState(
        icon: Icons.bar_chart,
        title: 'No stats yet',
        message: 'Add a service or a fill-up and your spending shows up here.',
      );
    } else {
      final result = StatsCalculator.calculate(
        services: services.allRecords,
        fuel: fuel.logs,
        range: _range,
        now: DateTime.now(),
        odometerResetAt: vehicle.odometerResetAt,
      );
      exportable = result;
      body = ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Wrap(
            spacing: 8,
            children: [
              for (final range in StatsRange.values)
                ChoiceChip(
                  label: Text(_labels[range]!),
                  selected: _range == range,
                  onSelected: (_) => setState(() => _range = range),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(_periodText(_range), style: theme.textTheme.bodySmall),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _NumberCard(
                  label: 'Total',
                  value: Formatters.peso(result.total),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _NumberCard(
                  label: 'Per km',
                  value: result.perKm == null
                      ? '—'
                      : Formatters.peso(result.perKm!),
                  note: result.perKm == null
                      ? 'Needs 2 odometer readings in this period'
                      : '${Formatters.km(result.kmDriven!)} driven',
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (!result.hasCosts)
            const Card(
              child: ListTile(
                leading: Icon(Icons.info_outline),
                title: Text('No costs in this period'),
                subtitle: Text('Pick a longer period, or add a service or fill-up.'),
              ),
            )
          else ...[
            if (result.months.length > 1) _MonthlyCard(months: result.months),
            _CategoryCard(
              categories: result.categories,
              total: result.total,
            ),
          ],
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('km/L trend', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 6),
                  Text(_trendText(fuel.stats)),
                  const SizedBox(height: 2),
                  Text('Based on all your fill-ups.',
                      style: theme.textTheme.bodySmall),
                ],
              ),
            ),
          ),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Stats'),
        actions: [
          if (exportable != null && vehicle != null)
            PopupMenuButton<bool>(
              tooltip: 'Export stats',
              icon: const Icon(Icons.ios_share),
              enabled: !_exporting,
              onSelected: (pdf) => _export(exportable!, vehicle.vehicName, pdf: pdf),
              itemBuilder: (_) => const [
                PopupMenuItem(value: false, child: Text('Export CSV')),
                PopupMenuItem(value: true, child: Text('Export PDF')),
              ],
            ),
          const VehicleSwitcher(),
          const SizedBox(width: 8),
        ],
      ),
      body: body,
    );
  }
}

class _NumberCard extends StatelessWidget {
  const _NumberCard({required this.label, required this.value, this.note});

  final String label;
  final String value;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: theme.textTheme.bodySmall),
            const SizedBox(height: 4),
            Text(
              value,
              style: theme.textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            if (note != null) ...[
              const SizedBox(height: 2),
              Text(note!, style: theme.textTheme.bodySmall),
            ],
          ],
        ),
      ),
    );
  }
}

class _MonthlyCard extends StatelessWidget {
  const _MonthlyCard({required this.months});

  final List<MonthCost> months;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final maxTotal = months.fold<double>(0, (m, c) => math.max(m, c.total));
    final month = DateFormat('MMM');
    final showAmounts = months.length <= 3;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Monthly cost', style: theme.textTheme.titleSmall),
            const SizedBox(height: 12),
            SizedBox(
              height: 130,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final m in months)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: Tooltip(
                          message:
                              '${month.format(m.month)}: ${Formatters.peso(m.total)}',
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              if (showAmounts)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 4),
                                  child: Text(
                                    Formatters.peso(m.total),
                                    style: theme.textTheme.labelSmall,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              Container(
                                height: maxTotal <= 0
                                    ? 3
                                    : math.max(3, 90 * m.total / maxTotal),
                                decoration: BoxDecoration(
                                  color: theme.colorScheme.primary,
                                  borderRadius: const BorderRadius.vertical(
                                      top: Radius.circular(4)),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                for (final m in months)
                  Expanded(
                    child: Text(
                      month.format(m.month),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({required this.categories, required this.total});

  final List<CategoryCost> categories;
  final double total;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('By category', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            for (final c in categories) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(c.name,
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                  const SizedBox(width: 8),
                  Text(Formatters.peso(c.amount)),
                ],
              ),
              const SizedBox(height: 4),
              LinearProgressIndicator(
                value: total <= 0 ? 0 : (c.amount / total).clamp(0.0, 1.0),
                minHeight: 8,
                borderRadius: BorderRadius.circular(4),
              ),
              const SizedBox(height: 12),
            ],
          ],
        ),
      ),
    );
  }
}
