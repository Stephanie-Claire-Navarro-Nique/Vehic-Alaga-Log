import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// A little one-colour car that drives in place, used inside busy buttons.
/// It is drawn in code (no image, no network), so it works offline too.
/// It stands still when the phone has "remove animations" turned on.
class CarLoader extends StatefulWidget {
  const CarLoader({super.key, this.width = 48, this.color});

  /// The height follows the width.
  final double width;

  /// Uses the app colour when not given.
  final Color? color;

  @override
  State<CarLoader> createState() => _CarLoaderState();
}

class _CarLoaderState extends State<CarLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _drive = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.of(context).disableAnimations) {
      _drive.stop();
    } else if (!_drive.isAnimating) {
      _drive.repeat();
    }
  }

  @override
  void dispose() {
    _drive.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading',
      child: CustomPaint(
        size: Size(widget.width, widget.width * 0.5),
        painter: _CarPainter(
          drive: _drive,
          color: widget.color ?? Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }
}

class _CarPainter extends CustomPainter {
  _CarPainter({required this.drive, required this.color})
      : super(repaint: drive);

  final Animation<double> drive;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    // Drawn on a 48 x 24 grid, then scaled to the asked size.
    canvas.scale(size.width / 48);
    final t = drive.value;

    final fill = Paint()..color = color;
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;

    // Speed lines behind the car.
    for (var i = 0; i < 2; i++) {
      final p = (t + i * 0.5) % 1.0;
      final x = 10 - p * 8;
      final y = 9.0 + i * 5;
      canvas.drawLine(Offset(x, y), Offset(x + 3, y), line);
    }

    // The body bounces a little.
    final bounce = math.sin(t * 2 * math.pi) * 0.6;
    canvas.save();
    canvas.translate(0, bounce);
    final body = Path()
      ..moveTo(13, 17)
      ..lineTo(13, 13)
      ..quadraticBezierTo(13.5, 11, 17, 10.5)
      ..lineTo(21, 5.5)
      ..quadraticBezierTo(22, 4, 24, 4)
      ..lineTo(32, 4)
      ..quadraticBezierTo(34, 4, 35.5, 5.5)
      ..lineTo(39.5, 10.5)
      ..quadraticBezierTo(45, 11, 45, 14)
      ..lineTo(45, 17)
      ..close();
    // Two windows, cut out of the body so it stays one colour.
    final windows = Path()
      ..moveTo(20.5, 10.5)
      ..lineTo(23.5, 6.5)
      ..lineTo(27.5, 6.5)
      ..lineTo(27.5, 10.5)
      ..close()
      ..moveTo(29.5, 6.5)
      ..lineTo(32.5, 6.5)
      ..lineTo(36, 10.5)
      ..lineTo(29.5, 10.5)
      ..close();
    canvas.drawPath(
        Path.combine(PathOperation.difference, body, windows), fill);
    canvas.restore();

    // Turning wheels.
    for (final x in const [20.0, 38.0]) {
      final center = Offset(x, 17.5);
      canvas.drawCircle(center, 3.6, line);
      final angle = t * 2 * math.pi;
      final spoke = Offset(math.cos(angle), math.sin(angle)) * 2.6;
      canvas.drawLine(center - spoke, center + spoke, line);
    }

    // The moving road.
    for (var i = 0; i < 5; i++) {
      final x = 4 + i * 10 - t * 10;
      canvas.drawLine(
          Offset(math.max(x, 3), 23), Offset(math.max(x + 4, 3), 23), line);
    }
  }

  @override
  bool shouldRepaint(_CarPainter old) => old.color != color;
}
