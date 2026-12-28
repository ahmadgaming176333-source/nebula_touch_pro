import 'package:flutter/widgets.dart';

import '../../domain/hud_config.dart';

class CrosshairPainter extends CustomPainter {
  CrosshairPainter({required this.config, required this.recoil})
      : super(repaint: recoil);

  final CrosshairConfig config;

  /// 1 right after a test shot, settling to 0.
  final Animation<double> recoil;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final gap = config.gapAt(recoil.value);
    final length = config.length;
    final half = config.thickness / 2;
    final shapes = <Rect>[
      if (length > 0) ...[
        Rect.fromLTRB(c.dx - half, c.dy - gap - length, c.dx + half, c.dy - gap),
        Rect.fromLTRB(c.dx - half, c.dy + gap, c.dx + half, c.dy + gap + length),
        Rect.fromLTRB(c.dx - gap - length, c.dy - half, c.dx - gap, c.dy + half),
        Rect.fromLTRB(c.dx + gap, c.dy - half, c.dx + gap + length, c.dy + half),
      ],
      if (config.centerDot)
        Rect.fromCircle(center: c, radius: config.thickness),
    ];
    // All outlines first, so no outline covers a neighbouring fill.
    if (config.outline > 0) {
      final outline = Paint()..color = const Color(0xFF000000);
      for (final shape in shapes) {
        canvas.drawRect(shape.inflate(config.outline), outline);
      }
    }
    final fill = Paint()..color = Color(config.colorArgb);
    for (final shape in shapes) {
      canvas.drawRect(shape, fill);
    }
  }

  @override
  bool shouldRepaint(CrosshairPainter oldDelegate) =>
      oldDelegate.config != config || oldDelegate.recoil != recoil;
}
