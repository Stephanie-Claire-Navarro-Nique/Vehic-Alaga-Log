import 'package:material_ui/material_ui.dart';

import '../logic/due_calculator.dart';

/// Status shown with a color, an icon AND a word, so color is never the only signal.
class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.status});

  final DueStatus status;

  static Color colorFor(DueStatus status, Brightness brightness) {
    final dark = brightness == Brightness.dark;
    switch (status) {
      case DueStatus.ok:
        return dark ? const Color(0xFF81C784) : const Color(0xFF2E7D32);
      case DueStatus.soon:
        return dark ? const Color(0xFFFFCA28) : const Color(0xFFB26A00);
      case DueStatus.overdue:
        return dark ? const Color(0xFFEF9A9A) : const Color(0xFFC62828);
      case DueStatus.unknown:
        return dark ? const Color(0xFFB0B0B0) : const Color(0xFF616161);
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = colorFor(status, Theme.of(context).brightness);
    late final IconData icon;
    late final String label;
    switch (status) {
      case DueStatus.ok:
        icon = Icons.check_circle_outline;
        label = 'OK';
      case DueStatus.soon:
        icon = Icons.warning_amber_rounded;
        label = 'Due soon';
      case DueStatus.overdue:
        icon = Icons.error_outline;
        label = 'Overdue';
      case DueStatus.unknown:
        icon = Icons.help_outline;
        label = 'No record yet';
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 4),
          Text(label,
              style: TextStyle(
                  color: color, fontSize: 12, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
