import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../core/theme.dart';
import '../../domain/drill_engine.dart';
import 'drill_controller.dart';

/// Reads controller state and never changes it.
class ArenaPainter extends CustomPainter {
  ArenaPainter(this.controller) : super(repaint: controller.frame);

  final DrillController controller;

  static const _fingerColors = [
    NebulaColors.cyan,
    NebulaColors.violet,
    NebulaColors.rose,
    Color(0xFFFFC857),
    Color(0xFF5AA9FF),
  ];
  static const _heatColumns = 6;
  static const _heatRows = 10;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = NebulaColors.background);
    _grid(canvas, size);
    if (controller.showHeatmap) _heatmap(canvas, size);
    _target(canvas);
    for (final trail in controller.fading) {
      final age = controller.clockMs - trail.releasedAtMs!;
      _trail(canvas, trail, 1 - age / DrillController.trailFadeMs);
    }
    for (final trail in controller.trails.values) {
      _trail(canvas, trail, 1);
    }
    _flashes(canvas);
    if (controller.phase == DrillPhase.countdown) {
      _label(
        canvas,
        '${controller.countdownSeconds}',
        size.center(Offset.zero),
        96,
      );
    }
  }

  void _grid(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = NebulaColors.violet.withValues(alpha: 0.10)
      ..strokeWidth = 1;
    for (var x = 0.0; x <= size.width; x += 40) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (var y = 0.0; y <= size.height; y += 40) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  void _heatmap(Canvas canvas, Size size) {
    final cells = controller.heat;
    if (cells.length != _heatColumns * _heatRows) return;
    final peak = cells.fold<int>(0, math.max);
    if (peak == 0) return;
    final w = size.width / _heatColumns;
    final h = size.height / _heatRows;
    final paint = Paint();
    for (var i = 0; i < cells.length; i++) {
      if (cells[i] == 0) continue;
      paint.color =
          NebulaColors.rose.withValues(alpha: 0.12 + 0.48 * cells[i] / peak);
      canvas.drawRect(
        Rect.fromLTWH(
          (i % _heatColumns) * w,
          (i ~/ _heatColumns) * h,
          w,
          h,
        ).deflate(1),
        paint,
      );
    }
  }

  void _target(Canvas canvas) {
    final target = controller.engine.target;
    if (target == null) return;
    final center = Offset(target.x, target.y);
    // Layered circles give a glow without a per-frame blur filter.
    canvas.drawCircle(
      center,
      target.radius + 8,
      Paint()..color = NebulaColors.cyan.withValues(alpha: 0.12),
    );
    canvas.drawCircle(
      center,
      target.radius,
      Paint()..color = NebulaColors.cyan.withValues(alpha: 0.30),
    );
    canvas.drawCircle(
      center,
      target.radius - 1.5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = NebulaColors.cyan,
    );
    canvas.drawCircle(center, 4, Paint()..color = NebulaColors.text);
  }

  void _trail(Canvas canvas, Trail trail, double opacity) {
    if (trail.points.isEmpty) return;
    final color = _fingerColors[trail.slot % _fingerColors.length];
    final alpha = opacity.clamp(0.0, 1.0);
    final paint = Paint()..strokeCap = StrokeCap.round;
    final count = trail.points.length;
    for (var i = 1; i < count; i++) {
      paint
        ..color = color.withValues(alpha: alpha * i / count)
        ..strokeWidth = 2 + 8 * i / count;
      canvas.drawLine(trail.points[i - 1], trail.points[i], paint);
    }
    final tip = trail.points.last;
    canvas.drawCircle(
      tip,
      22,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = color.withValues(alpha: alpha),
    );
    // Above the fingertip, where the finger does not hide it.
    if (alpha == 1) {
      _label(canvas, '${trail.slot + 1}', tip - const Offset(0, 36), 14);
    }
  }

  void _flashes(Canvas canvas) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    for (final flash in controller.flashes) {
      final t = ((controller.clockMs - flash.bornMs) / DrillController.flashMs)
          .clamp(0.0, 1.0);
      paint.color = (flash.hit ? NebulaColors.cyan : NebulaColors.rose)
          .withValues(alpha: 1 - t);
      canvas.drawCircle(flash.position, 14 + 34 * t, paint);
    }
  }

  void _label(Canvas canvas, String text, Offset center, double fontSize) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: NebulaStyles.numeric.copyWith(fontSize: fontSize),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, center - painter.size.center(Offset.zero));
    painter.dispose();
  }

  @override
  bool shouldRepaint(ArenaPainter oldDelegate) =>
      oldDelegate.controller != controller;
}
