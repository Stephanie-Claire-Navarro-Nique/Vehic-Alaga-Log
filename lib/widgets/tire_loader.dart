import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// A spinning tire, used instead of the plain round progress circle.
/// It is drawn in code (no image, no network), so it works offline too.
/// It stands still when the phone has "remove animations" turned on.
class TireLoader extends StatefulWidget {
  const TireLoader({super.key, this.size = 56, this.label});

  final double size;

  /// Optional words under the tire, for example "Loading your vehicles...".
  final String? label;

  @override
  State<TireLoader> createState() => _TireLoaderState();
}

class _TireLoaderState extends State<TireLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.of(context).disableAnimations) {
      _spin.stop();
    } else if (!_spin.isAnimating) {
      _spin.repeat();
    }
  }

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final painter = _TirePainter(
      tire: isDark ? const Color(0xFF7A8284) : const Color(0xFF3B3A36),
      tread: isDark ? const Color(0xFF9BA3A5) : const Color(0xFF5C5A52),
      rim: const Color(0xFFFFE9BA),
      spoke: isDark ? const Color(0xFFC9D2D4) : const Color(0xFFB9C4C6),
      accent: theme.colorScheme.primary,
    );
    return Semantics(
      label: widget.label ?? 'Loading',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          RotationTransition(
            turns: _spin,
            child: CustomPaint(
              size: Size.square(widget.size),
              painter: painter,
            ),
          ),
          if (widget.label != null) ...[
            const SizedBox(height: 12),
            Text(
              widget.label!,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TirePainter extends CustomPainter {
  const _TirePainter({
    required this.tire,
    required this.tread,
    required this.rim,
    required this.spoke,
    required this.accent,
  });

  final Color tire;
  final Color tread;
  final Color rim;
  final Color spoke;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;

    // The rubber.
    canvas.drawCircle(c, r, Paint()..color = tire);

    // Tread blocks around the edge.
    final treadPaint = Paint()
      ..color = tread
      ..strokeWidth = r * 0.10
      ..strokeCap = StrokeCap.round;
    const blocks = 16;
    for (var i = 0; i < blocks; i++) {
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(i * 2 * math.pi / blocks);
      canvas.drawLine(Offset(0, -r * 0.80), Offset(0, -r * 0.95), treadPaint);
      canvas.restore();
    }

    // The rim, with a thin dark edge.
    final rimR = r * 0.62;
    canvas.drawCircle(c, rimR, Paint()..color = rim);
    canvas.drawCircle(
      c,
      rimR,
      Paint()
        ..color = tire
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.05,
    );

    // Five spokes. One uses the app colour, so the turning is easy to see.
    final spokePaint = Paint()
      ..strokeWidth = r * 0.12
      ..strokeCap = StrokeCap.round;
    const spokes = 5;
    for (var i = 0; i < spokes; i++) {
      spokePaint.color = i == 0 ? accent : spoke;
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(i * 2 * math.pi / spokes);
      canvas.drawLine(Offset(0, -r * 0.12), Offset(0, -rimR * 0.88), spokePaint);
      canvas.restore();
    }

    // The hub in the middle.
    canvas.drawCircle(c, r * 0.14, Paint()..color = tire);
    canvas.drawCircle(c, r * 0.06, Paint()..color = rim);
  }

  @override
  bool shouldRepaint(_TirePainter old) =>
      old.tire != tire ||
      old.tread != tread ||
      old.rim != rim ||
      old.spoke != spoke ||
      old.accent != accent;
}
