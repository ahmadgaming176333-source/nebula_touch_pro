import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../domain/hud_config.dart';

class LayoutEditor extends StatelessWidget {
  const LayoutEditor({
    super.key,
    required this.config,
    required this.onPreview,
    required this.onCommit,
  });

  final HudConfig config;

  /// Called while dragging; nothing is saved yet.
  final ValueChanged<HudConfig> onPreview;
  final ValueChanged<HudConfig> onCommit;

  static const _size = 44.0;

  static String _gripLabel(ClawGrip grip) => switch (grip) {
        ClawGrip.thumbs => 'Thumbs',
        ClawGrip.threeFinger => '3-finger',
        ClawGrip.fourFinger => '4-finger',
      };

  @override
  Widget build(BuildContext context) {
    // Shape of this device's safe area when held in landscape.
    final screen = MediaQuery.sizeOf(context);
    final insets = MediaQuery.viewPaddingOf(context);
    final width = screen.width - insets.horizontal;
    final height = screen.height - insets.vertical;
    final aspect = math.max(width, height) / math.min(width, height);

    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 6,
                  children: [
                    for (final grip in ClawGrip.values)
                      ChoiceChip(
                        label: Text(_gripLabel(grip)),
                        selected: config.grip == grip,
                        // Choosing a grip replaces the custom positions.
                        onSelected: config.locked
                            ? null
                            : (_) => onCommit(config.withGrip(grip)),
                      ),
                  ],
                ),
              ),
              IconButton(
                tooltip: config.locked ? 'Unlock layout' : 'Lock layout',
                icon: Icon(config.locked ? Icons.lock : Icons.lock_open),
                onPressed: () =>
                    onCommit(config.copyWith(locked: !config.locked)),
              ),
            ],
          ),
          Expanded(
            child: Center(
              child: AspectRatio(
                aspectRatio: aspect,
                child: DecoratedBox(
                  decoration: NebulaStyles.glass(accent: NebulaColors.cyan),
                  child: LayoutBuilder(builder: _buttons),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          const GlassCard(
            padding: EdgeInsets.all(10),
            accent: NebulaColors.rose,
            child: Text(
              'Preview only. It cannot move another app’s buttons or raise '
              'the touch or sensitivity limits set by your OS and games.',
              style: TextStyle(fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buttons(BuildContext context, BoxConstraints box) {
    final spanX = math.max(1.0, box.maxWidth - _size);
    final spanY = math.max(1.0, box.maxHeight - _size);
    return Stack(
      children: [
        for (final b in config.buttons)
          Positioned(
            key: ValueKey(b.id),
            left: b.x * spanX,
            top: b.y * spanY,
            width: _size,
            height: _size,
            child: GestureDetector(
              onPanUpdate: config.locked
                  ? null
                  : (d) => onPreview(
                        config.moveButton(
                          b.id,
                          b.x + d.delta.dx / spanX,
                          b.y + d.delta.dy / spanY,
                        ),
                      ),
              onPanEnd: config.locked ? null : (_) => onCommit(config),
              onPanCancel: config.locked ? null : () => onCommit(config),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: NebulaColors.violet.withValues(alpha: 0.35),
                  border: Border.all(
                    color: config.locked
                        ? NebulaColors.muted
                        : NebulaColors.cyan,
                    width: 2,
                  ),
                ),
                child: Center(
                  child: Text(b.label, style: const TextStyle(fontSize: 10)),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
