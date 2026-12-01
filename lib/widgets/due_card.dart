import 'package:material_ui/material_ui.dart';

import '../controllers/reminder_controller.dart';
import '../logic/due_calculator.dart';
import '../utils/formatters.dart';
import 'status_chip.dart';

/// Shows one rule: name, status, the due point, remaining km and days.
class DueCard extends StatelessWidget {
  const DueCard({
    super.key,
    required this.item,
    this.onTap,
    this.onLogService,
    this.onToggle,
  });

  final DueItem item;
  final VoidCallback? onTap;
  final VoidCallback? onLogService;
  final ValueChanged<bool>? onToggle;

  static String _left(int? value, String unit) {
    if (value == null) return '';
    return value >= 0 ? '$value $unit left' : '${-value} $unit over';
  }

  List<String> _lines() {
    final info = item.info;
    final lines = <String>[];
    if (info.status == DueStatus.unknown) {
      lines.add('Every ${_interval()}');
      return lines;
    }
    if (info.dueKm != null) {
      lines.add('Due ${Formatters.km(info.dueKm!)} · ${_left(info.kmLeft, 'km')}');
    }
    if (info.dueDate != null) {
      lines.add('Due ${Formatters.date(info.dueDate!)} · ${_left(info.daysLeft, 'days')}');
    }
    return lines;
  }

  String _interval() {
    final parts = <String>[];
    if (item.rule.intervalKm != null) {
      parts.add(Formatters.km(item.rule.intervalKm!));
    }
    if (item.rule.intervalMonths != null) {
      parts.add('${item.rule.intervalMonths} months');
    }
    return parts.join(' or ');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final info = item.info;
    final enabled = item.rule.enabled;
    final color = StatusChip.colorFor(info.status, theme.brightness);

    return Opacity(
      opacity: enabled ? 1 : 0.55,
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(item.rule.serviceName,
                          style: theme.textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w600)),
                    ),
                    StatusChip(status: info.status),
                  ],
                ),
                const SizedBox(height: 4),
                for (final line in _lines())
                  Text(line, style: theme.textTheme.bodySmall),
                if (info.status != DueStatus.unknown) ...[
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: info.progress,
                    color: color,
                    minHeight: 6,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ],
                if (onLogService != null || onToggle != null) ...[
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      if (onLogService != null)
                        OutlinedButton(
                          onPressed: onLogService,
                          child: const Text('Log service'),
                        )
                      else
                        const SizedBox.shrink(),
                      if (onToggle != null)
                        Switch(value: enabled, onChanged: onToggle),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
