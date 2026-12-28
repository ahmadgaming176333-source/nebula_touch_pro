import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../core/theme.dart';
import '../../domain/prompt_builder.dart';

/// An original frame preview. It does not render the AI prompt.
class AvatarPainter extends CustomPainter {
  const AvatarPainter({
    required this.style,
    required this.accent,
    required this.initials,
  });

  final PromptStyle style;
  final Color accent;
  final String initials;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 16;
    if (r <= 0) return;
    canvas.drawCircle(c, r, Paint()..color = NebulaColors.surface);

    if (style == PromptStyle.cyberpunkNebula) _nebula(canvas, c, r);
    if (initials.isEmpty) {
      _silhouette(canvas, c, r);
    } else {
      _monogram(canvas, c, r);
    }

    switch (style) {
      case PromptStyle.esports:
        _glowStroke(canvas, _hexagon(c, r), 5);
      case PromptStyle.minimalist:
        _glowStroke(
          canvas,
          Path()..addOval(Rect.fromCircle(center: c, radius: r)),
          2,
        );
      case PromptStyle.cyberpunkNebula:
        for (var i = 0; i < 3; i++) {
          final arc = Path()
            ..addArc(
              Rect.fromCircle(center: c, radius: r),
              i * math.pi * 2 / 3,
              math.pi / 2,
            );
          _glowStroke(canvas, arc, 4);
        }
    }
  }

  Path _hexagon(Offset c, double r) {
    final points = [
      for (var i = 0; i < 6; i++)
        c + Offset.fromDirection(math.pi / 3 * i - math.pi / 2, r),
    ];
    return Path()..addPolygon(points, true);
  }

  void _glowStroke(Canvas canvas, Path path, double width) {
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
      path,
      base
        ..strokeWidth = width * 2.5
        ..color = accent.withValues(alpha: 0.6)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );
    canvas.drawPath(
      path,
      base
        ..strokeWidth = width
        ..color = accent
        ..maskFilter = null,
    );
  }

  void _nebula(Canvas canvas, Offset c, double r) {
    final bounds = Rect.fromCircle(center: c, radius: r);
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.5, -0.5),
          colors: [
            NebulaColors.violet.withValues(alpha: 0.55),
            NebulaColors.surface.withValues(alpha: 0),
          ],
        ).createShader(bounds),
    );
    // Fixed seed keeps the stars still between repaints.
    final random = math.Random(7);
    final star = Paint()..color = NebulaColors.text.withValues(alpha: 0.7);
    for (var i = 0; i < 30; i++) {
      final at = c +
          Offset.fromDirection(
            random.nextDouble() * math.pi * 2,
            random.nextDouble() * r * 0.9,
          );
      canvas.drawCircle(at, 0.5 + random.nextDouble(), star);
    }
  }

  void _silhouette(Canvas canvas, Offset c, double r) {
    final body = Path()
      ..addOval(
        Rect.fromCircle(center: c - Offset(0, r * 0.18), radius: r * 0.28),
      )
      ..addArc(
        Rect.fromCenter(
          center: c + Offset(0, r * 0.62),
          width: r * 1.1,
          height: r * 0.9,
        ),
        math.pi,
        math.pi,
      );
    canvas.drawPath(body, Paint()..color = NebulaColors.background);
    // Rim light along the outline.
    canvas.drawPath(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = accent,
    );
  }

  void _monogram(Canvas canvas, Offset c, double r) {
    final painter = TextPainter(
      text: TextSpan(
        text: initials,
        style: NebulaStyles.numeric.copyWith(
          fontSize: r * 0.75,
          shadows: [Shadow(color: accent, blurRadius: 16)],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: r * 2);
    painter.paint(canvas, c - painter.size.center(Offset.zero));
    painter.dispose();
  }

  @override
  bool shouldRepaint(AvatarPainter oldDelegate) =>
      oldDelegate.style != style ||
      oldDelegate.accent != accent ||
      oldDelegate.initials != initials;
}
