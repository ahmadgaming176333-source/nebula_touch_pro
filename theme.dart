import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

abstract final class NebulaColors {
  static const background = Color(0xFF050711);
  static const surface = Color(0xFF0E1428);
  static const cyan = Color(0xFF00F5D4);
  static const violet = Color(0xFF8B5CF6);
  static const rose = Color(0xFFFF4D6D);
  static const text = Color(0xFFEAF0FF);
  static const muted = Color(0xFF93A0C2);
}

enum ScreenClass { compact, medium, expanded }

abstract final class Breakpoints {
  static const medium = 600.0;
  static const expanded = 1024.0;

  static ScreenClass of(double width) {
    if (width >= expanded) return ScreenClass.expanded;
    if (width >= medium) return ScreenClass.medium;
    return ScreenClass.compact;
  }
}

extension NebulaContext on BuildContext {
  ScreenClass get screenClass => Breakpoints.of(MediaQuery.sizeOf(this).width);
}

abstract final class NebulaStyles {
  /// Fixed-width digits so live counters do not shift.
  static const numeric = TextStyle(
    color: NebulaColors.text,
    fontSize: 24,
    fontWeight: FontWeight.w700,
    fontFeatures: [ui.FontFeature.tabularFigures()],
  );

  static List<BoxShadow> glow(Color color, {double strength = 1}) => [
        BoxShadow(
          color: color.withValues(alpha: (0.35 * strength).clamp(0.0, 1.0)),
          blurRadius: 18 * strength,
        ),
      ];

  /// Glass look without BackdropFilter, which is costly beside live canvases.
  static BoxDecoration glass({Color accent = NebulaColors.violet}) =>
      BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            NebulaColors.surface.withValues(alpha: 0.95),
            NebulaColors.surface.withValues(alpha: 0.70),
          ],
        ),
      );
}

class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.accent = NebulaColors.violet,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final Color accent;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: NebulaStyles.glass(accent: accent),
        child: Material(
          type: MaterialType.transparency,
          child: Padding(padding: padding, child: child),
        ),
      );
}

ThemeData buildNebulaTheme() {
  const scheme = ColorScheme.dark(
    primary: NebulaColors.cyan,
    onPrimary: NebulaColors.background,
    secondary: NebulaColors.violet,
    onSecondary: NebulaColors.text,
    error: NebulaColors.rose,
    onError: NebulaColors.background,
    surface: NebulaColors.surface,
    onSurface: NebulaColors.text,
    onSurfaceVariant: NebulaColors.muted,
  );
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: NebulaColors.background,
    appBarTheme: const AppBarTheme(
      backgroundColor: NebulaColors.background,
      foregroundColor: NebulaColors.text,
      elevation: 0,
    ),
  );
}
