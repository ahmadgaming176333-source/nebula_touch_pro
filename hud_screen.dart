import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../data/app_repository.dart';
import '../../data/storage_adapter.dart';
import '../../domain/hud_config.dart';
import 'crosshair_painter.dart';
import 'layout_editor.dart';

class HudScreen extends StatefulWidget {
  const HudScreen({super.key, required this.repository});

  final AppRepository repository;

  @override
  State<HudScreen> createState() => _HudScreenState();
}

class _HudScreenState extends State<HudScreen>
    with SingleTickerProviderStateMixin {
  static const _swatches = <(String, int)>[
    ('Cyan', 0xFF00F5D4),
    ('Violet', 0xFF8B5CF6),
    ('Rose', 0xFFFF4D6D),
    ('Yellow', 0xFFFFE14D),
    ('Green', 0xFF4DFF7C),
    ('White', 0xFFFFFFFF),
  ];

  late final _recoil = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 350),
  );

  /// Edits shown before storage has accepted them.
  HudConfig? _draft;

  @override
  void dispose() {
    _recoil.dispose();
    super.dispose();
  }

  void _preview(HudConfig next) => setState(() => _draft = next);

  Future<void> _commit(HudConfig next) async {
    _preview(next);
    try {
      await widget.repository.saveHud(next);
    } on StorageException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Not saved. ${error.message}')),
      );
    }
    if (mounted && identical(_draft, next)) setState(() => _draft = null);
  }

  void _fire() {
    _recoil.value = 1;
    _recoil.reverse();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        child: DefaultTabController(
          length: 2,
          child: ListenableBuilder(
            listenable: widget.repository,
            builder: (context, _) {
              final config = _draft ?? widget.repository.hud;
              return Column(
                children: [
                  const TabBar(
                    tabs: [Tab(text: 'Crosshair'), Tab(text: 'Layout')],
                  ),
                  Expanded(
                    child: TabBarView(
                      // Swiping would compete with dragging HUD buttons.
                      physics: const NeverScrollableScrollPhysics(),
                      children: [
                        _crosshair(config),
                        LayoutEditor(
                          config: config,
                          onPreview: _preview,
                          onCommit: _commit,
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      );

  Widget _crosshair(HudConfig config) {
    final c = config.crosshair;

    Widget slider(
      String label,
      double value,
      double min,
      double max,
      CrosshairConfig Function(double) apply,
    ) =>
        Row(
          children: [
            SizedBox(width: 84, child: Text(label)),
            Expanded(
              child: Slider(
                value: value,
                min: min,
                max: max,
                divisions: (max - min).round(),
                label: '${value.round()}',
                onChanged: (v) =>
                    _preview(config.copyWith(crosshair: apply(v))),
                onChangeEnd: (v) =>
                    _commit(config.copyWith(crosshair: apply(v))),
              ),
            ),
            SizedBox(
              width: 28,
              child: Text(
                '${value.round()}',
                style: NebulaStyles.numeric.copyWith(fontSize: 15),
              ),
            ),
          ],
        );

    return Column(
      children: [
        // The preview stays visible while the controls scroll.
        Container(
          height: 150,
          width: double.infinity,
          margin: const EdgeInsets.all(12),
          decoration: NebulaStyles.glass(),
          child: CustomPaint(
            painter: CrosshairPainter(config: c, recoil: _recoil),
          ),
        ),
        FilledButton(onPressed: _fire, child: const Text('Test recoil')),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: [
              slider('Length', c.length, 0, 40, (v) => c.copyWith(length: v)),
              slider(
                'Thickness',
                c.thickness,
                1,
                8,
                (v) => c.copyWith(thickness: v),
              ),
              slider('Gap', c.gap, 0, 30, (v) => c.copyWith(gap: v)),
              slider('Outline', c.outline, 0, 4, (v) => c.copyWith(outline: v)),
              slider('Bloom', c.bloom, 0, 30, (v) => c.copyWith(bloom: v)),
              SwitchListTile(
                title: const Text('Center dot'),
                value: c.centerDot,
                onChanged: (v) => _commit(
                  config.copyWith(crosshair: c.copyWith(centerDot: v)),
                ),
              ),
              Wrap(
                alignment: WrapAlignment.center,
                children: [
                  for (final (name, argb) in _swatches)
                    IconButton(
                      tooltip: name,
                      iconSize: 32,
                      color: Color(argb),
                      icon: Icon(
                        c.colorArgb == argb
                            ? Icons.check_circle
                            : Icons.circle,
                      ),
                      onPressed: () => _commit(
                        config.copyWith(
                          crosshair: c.copyWith(colorArgb: argb),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
