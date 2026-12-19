import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Colors taken from the Vehic-Alaga Log logo.
class AppColors {
  static const teal = Color(0xFF0B778C); // "Alaga"
  static const tealDeep = Color(0xFF075566);
  static const green = Color(0xFF09B22C); // the underline
  static const cream = Color(0xFFFFE8B8); // logo background
  static const charcoal = Color(0xFF322E24); // "Vehic"
  static const aqua = Color(0xFF66D9E8); // the sleeve
}

class AppTheme {
  static ThemeData get light => _build(Brightness.light);
  static ThemeData get dark => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.teal,
      brightness: brightness,
    ).copyWith(
      primary: isDark ? AppColors.aqua : AppColors.teal,
      onPrimary: isDark ? const Color(0xFF00363E) : Colors.white,
      secondaryContainer:
          isDark ? const Color(0xFF5A4A1F) : AppColors.cream,
      onSecondaryContainer: isDark ? AppColors.cream : AppColors.charcoal,
      surface: isDark ? const Color(0xFF1B1914) : const Color(0xFFFFFCF6),
      onSurface: isDark ? const Color(0xFFF3EEE0) : AppColors.charcoal,
    );
    final card = isDark ? const Color(0xFF28251D) : Colors.white;
    final line = isDark ? const Color(0xFF464033) : const Color(0xFFF3EBDA);
    final round = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      // See-through, so the background below shows on every screen.
      scaffoldBackgroundColor: Colors.transparent,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {TargetPlatform.android: _BackgroundTransitions()},
      ),
      appBarTheme: AppBarThemeData(
        // Light mode: a gentle cream tint, lighter than the old header.
        backgroundColor: isDark
            ? scheme.secondaryContainer
            : const Color(0xFFFFF0D0),
        foregroundColor:
            isDark ? scheme.onSecondaryContainer : scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        elevation: 0,
        // A thin line under the header so it reads as a header.
        shape: Border(
          bottom: BorderSide(
            color: isDark ? line : const Color(0xFFF0DDB0),
          ),
        ),
        titleTextStyle: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w600,
          color: isDark ? scheme.onSecondaryContainer : scheme.onSurface,
        ),
      ),
      dividerTheme: DividerThemeData(color: line, space: 1, thickness: 1),
      cardTheme: CardThemeData(
        color: card,
        elevation: 0,
        shape: round.copyWith(side: BorderSide(color: line)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: card,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        // Long warnings and hints wrap to the next line instead of "...".
        errorMaxLines: 4,
        helperMaxLines: 4,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        indicatorColor: isDark
            ? scheme.secondaryContainer
            : AppColors.teal.withValues(alpha: 0.12),
      ),
      listTileTheme: ListTileThemeData(iconColor: scheme.primary),
    );
  }
}

/// Paints the app background behind every page, then animates as usual.
class _BackgroundTransitions extends PageTransitionsBuilder {
  const _BackgroundTransitions();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return const ZoomPageTransitionsBuilder().buildTransitions<T>(
      route,
      context,
      animation,
      secondaryAnimation,
      CustomPaint(painter: _TirePainter(dark), child: child),
    );
  }
}

/// A soft cream gradient with faint tires, like the wheel in the logo.
class _TirePainter extends CustomPainter {
  const _TirePainter(this.dark);

  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final area = Offset.zero & size;
    canvas.drawRect(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: dark
              ? const [Color(0xFF221F18), Color(0xFF14211F)]
              : const [Color(0xFFFFFAEE), Color(0xFFF4FAF9)],
        ).createShader(area),
    );
    final color = (dark ? AppColors.aqua : AppColors.teal)
        .withValues(alpha: dark ? 0.07 : 0.035);
    _tire(canvas, Offset(size.width, size.height * 0.78), 150, color);
    _tire(canvas, Offset(0, size.height * 0.28), 90, color);
  }

  void _tire(Canvas canvas, Offset center, double radius, Color color) {
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke;
    canvas.drawCircle(center, radius, line..strokeWidth = 26);
    canvas.drawCircle(center, radius * 0.55, line..strokeWidth = 8);
    // Tread marks around the outside.
    line.strokeWidth = 8;
    for (var i = 0; i < 24; i++) {
      final angle = i * math.pi / 12;
      final way = Offset(math.cos(angle), math.sin(angle));
      canvas.drawLine(
          center + way * (radius + 17), center + way * (radius + 28), line);
    }
  }

  @override
  bool shouldRepaint(_TirePainter old) => old.dark != dark;
}