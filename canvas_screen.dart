import 'package:material_ui/material_ui.dart';

import '../../core/telemetry.dart';
import '../../core/theme.dart';
import '../../data/app_repository.dart';
import '../../domain/drill_engine.dart';
import 'arena_painter.dart';
import 'drill_controller.dart';
import 'session_summary.dart';

class CanvasScreen extends StatefulWidget {
  const CanvasScreen({
    super.key,
    required this.repository,
    this.active = true,
  });

  final AppRepository repository;

  /// False while another tab is showing; a running drill is then paused.
  final bool active;

  @override
  State<CanvasScreen> createState() => _CanvasScreenState();
}

class _CanvasScreenState extends State<CanvasScreen>
    with SingleTickerProviderStateMixin {
  late final DrillController _controller;
  DrillMode _mode = DrillMode.staticTarget;
  SessionRecord? _summarised;

  @override
  void initState() {
    super.initState();
    _controller = DrillController(
      vsync: this,
      repository: widget.repository,
      mode: _mode,
    )..addListener(_onChange);
  }

  @override
  void didUpdateWidget(CanvasScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active && !widget.active) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _controller.pause();
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onChange() {
    final record = _controller.record;
    if (record == null || identical(record, _summarised)) return;
    _summarised = record;
    WidgetsBinding.instance.addPostFrameCallback((_) => _summary(record));
  }

  Future<void> _summary(SessionRecord record) async {
    if (!mounted || !widget.active) return;
    final again = await showSessionSummary(context, record);
    if (again && mounted) _start();
  }

  /// Haptic strength follows the first favourite profile.
  void _start() {
    final favorites = widget.repository.profiles.where((p) => p.favorite);
    _controller.hapticIntensity =
        favorites.isEmpty ? 0.6 : favorites.first.hapticIntensity;
    _controller.start(_mode);
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        child: ListenableBuilder(
          listenable: _controller,
          builder: (context, _) => Column(
            children: [
              _toolbar(),
              _scoreboard(),
              Expanded(child: _arena()),
            ],
          ),
        ),
      );

  Widget _toolbar() {
    final phase = _controller.phase;
    final live =
        phase == DrillPhase.running || phase == DrillPhase.countdown;
    final busy = live || phase == DrillPhase.paused;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 4, 0),
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final mode in DrillMode.values)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(mode.label),
                        selected: mode == _mode,
                        onSelected: busy
                            ? null
                            : (_) => setState(() => _mode = mode),
                      ),
                    ),
                ],
              ),
            ),
          ),
          IconButton(
            tooltip: 'Hit heatmap',
            isSelected: _controller.showHeatmap,
            onPressed: _controller.toggleHeatmap,
            icon: const Icon(Icons.grid_view),
          ),
          IconButton(
            tooltip: 'Pause',
            onPressed: live ? _controller.pause : null,
            icon: const Icon(Icons.pause),
          ),
        ],
      ),
    );
  }

  Widget _scoreboard() {
    final values = <(String, String)>[
      ('Time', '${_controller.secondsLeft}s'),
      ('Hits', '${_controller.hits}'),
      ('Misses', '${_controller.misses}'),
      ('Streak', '${_controller.streak}'),
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          for (final (label, value) in values)
            Expanded(
              child: Column(
                children: [
                  Text(value, style: NebulaStyles.numeric),
                  Text(
                    label,
                    style: const TextStyle(color: NebulaColors.muted),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _arena() => LayoutBuilder(
        builder: (context, constraints) {
          _controller.resize(constraints.biggest);
          return Stack(
            fit: StackFit.expand,
            children: [
              Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: _controller.pointerDown,
                onPointerMove: _controller.pointerMove,
                onPointerUp: _controller.pointerEnd,
                onPointerCancel: _controller.pointerEnd,
                child: ClipRect(
                  child: RepaintBoundary(
                    child: CustomPaint(painter: ArenaPainter(_controller)),
                  ),
                ),
              ),
              ..._overlay(),
            ],
          );
        },
      );

  List<Widget> _overlay() {
    final actions = switch (_controller.phase) {
      DrillPhase.idle => [
          FilledButton(onPressed: _start, child: const Text('Start drill')),
        ],
      DrillPhase.paused => [
          FilledButton(
            onPressed: _controller.resume,
            child: const Text('Resume'),
          ),
          TextButton(onPressed: _start, child: const Text('Restart')),
        ],
      DrillPhase.finished => [
          FilledButton(onPressed: _start, child: const Text('Play again')),
          TextButton(
            onPressed: () => _summary(_controller.record!),
            child: const Text('View summary'),
          ),
        ],
      DrillPhase.countdown || DrillPhase.running => const <Widget>[],
    };
    final error = _controller.saveError;
    return [
      if (actions.isNotEmpty)
        Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: GlassCard(
              accent: NebulaColors.cyan,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (error != null)
                    Text(
                      'Session not saved. $error',
                      style: const TextStyle(color: NebulaColors.rose),
                    ),
                  ...actions,
                ],
              ),
            ),
          ),
        ),
    ];
  }
}
