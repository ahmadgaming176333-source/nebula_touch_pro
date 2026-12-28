import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../../core/haptics.dart';
import '../../core/telemetry.dart';
import '../../data/app_repository.dart';
import '../../data/storage_adapter.dart';
import '../../domain/drill_engine.dart';

class Trail {
  Trail(this.slot);

  /// Order in which the finger landed, used for its colour and number.
  final int slot;
  final List<Offset> points = [];
  int? releasedAtMs;
}

class Flash {
  const Flash(this.position, this.hit, this.bornMs);
  final Offset position;
  final bool hit;
  final int bornMs;
}

/// [frame] drives repaints every tick. notifyListeners() fires only when a
/// value shown by widgets changes, so the widget tree is not rebuilt at 120 Hz.
class DrillController extends ChangeNotifier {
  DrillController({
    required TickerProvider vsync,
    required this.repository,
    required DrillMode mode,
    this.hapticIntensity = 0.6,
    Haptics? haptics,
  })  : engine = DrillEngine(mode: mode),
        _haptics = haptics ?? Haptics() {
    _ticker = vsync.createTicker(_onTick);
    _lifecycle = AppLifecycleListener(onInactive: pause);
  }

  static const trailFadeMs = 250;
  static const flashMs = 300;
  static const maxTrailPoints = 24;

  final AppRepository repository;
  double hapticIntensity;
  final Haptics _haptics;
  DrillEngine engine;

  late final Ticker _ticker;
  late final AppLifecycleListener _lifecycle;
  final ValueNotifier<int> frame = ValueNotifier(0);
  final Stopwatch _sinceTick = Stopwatch();
  final Map<int, Trail> trails = {};
  final List<Trail> fading = [];
  final List<Flash> flashes = [];

  Duration _lastTick = Duration.zero;
  int _carryUs = 0;
  int clockMs = 0;
  int hits = 0;
  int misses = 0;
  int streak = 0;
  List<int> heat = const [];
  bool showHeatmap = false;
  SessionRecord? record;
  String? saveError;
  DateTime _startedAt = DateTime.now();
  (DrillPhase, int, int)? _shown;
  bool _disposed = false;

  DrillPhase get phase => engine.phase;
  DrillMode get mode => engine.mode;
  int get secondsLeft => (engine.remainingMs / 1000).ceil();
  int get countdownSeconds => (engine.countdownLeftMs / 1000).ceil();

  /// Call from layout. It deliberately does not notify during build.
  void resize(Size size) => engine.resize(size.width, size.height);

  void start([DrillMode? nextMode]) {
    if (engine.width <= 0 || engine.height <= 0) return;
    _ticker.stop();
    engine = DrillEngine(mode: nextMode ?? mode)
      ..resize(engine.width, engine.height)
      ..start();
    trails.clear();
    fading.clear();
    flashes.clear();
    hits = misses = streak = 0;
    heat = const [];
    record = null;
    saveError = null;
    _startedAt = DateTime.now();
    _run();
    _publish(force: true);
  }

  void pause() {
    if (phase != DrillPhase.running && phase != DrillPhase.countdown) return;
    engine.pause();
    _ticker.stop();
    trails.clear();
    fading.clear();
    flashes.clear();
    _publish();
  }

  void resume() {
    if (phase != DrillPhase.paused) return;
    engine.resume();
    _run();
    _publish();
  }

  void toggleHeatmap() {
    showHeatmap = !showHeatmap;
    _publish(force: true);
  }

  void _run() {
    _lastTick = Duration.zero;
    _carryUs = 0;
    _sinceTick
      ..reset()
      ..start();
    _ticker.start();
  }

  void _onTick(Duration elapsed) {
    // Capped so one long stall cannot skip through several targets.
    final deltaUs = math.min((elapsed - _lastTick).inMicroseconds, 100000);
    _lastTick = elapsed;
    _sinceTick.reset();
    _carryUs += deltaUs;
    final deltaMs = _carryUs ~/ 1000;
    _carryUs %= 1000;
    clockMs += deltaMs;

    final before = engine.target;
    final expired =
        before == null ? null : Offset(before.x, before.y);
    engine.tick(deltaMs);
    if (expired != null &&
        phase == DrillPhase.running &&
        !identical(before, engine.target)) {
      _score(expired, hit: false);
    }

    fading.removeWhere((t) => clockMs - t.releasedAtMs! > trailFadeMs);
    flashes.removeWhere((f) => clockMs - f.bornMs > flashMs);
    if (phase == DrillPhase.finished) {
      _finish();
    } else {
      _publish();
    }
  }

  void pointerDown(PointerDownEvent event) {
    final at = event.localPosition;
    final hit = engine.pointerDown(
      event.pointer,
      at.dx,
      at.dy,
      sinceTickMs: math.min(_sinceTick.elapsedMilliseconds, 34),
    );
    if (hit == null) return;
    var slot = 0;
    while (trails.values.any((t) => t.slot == slot)) {
      slot++;
    }
    trails[event.pointer] = Trail(slot)..points.add(at);
    _score(at, hit: hit);
    if (hit) heat = DrillEngine.heatmap(engine.events);
    _publish();
  }

  void pointerMove(PointerMoveEvent event) {
    final trail = trails[event.pointer];
    if (trail == null) return;
    final at = event.localPosition;
    engine.pointerMove(event.pointer, at.dx, at.dy);
    trail.points.add(at);
    if (trail.points.length > maxTrailPoints) trail.points.removeAt(0);
  }

  /// Handles both pointer up and pointer cancel.
  void pointerEnd(PointerEvent event) {
    engine.pointerUp(event.pointer);
    final trail = trails.remove(event.pointer);
    if (trail != null) fading.add(trail..releasedAtMs = clockMs);
  }

  void _score(Offset at, {required bool hit}) {
    if (hit) {
      hits++;
      streak++;
    } else {
      misses++;
      streak = 0;
    }
    flashes.add(Flash(at, hit, clockMs));
    final cue = !hit
        ? HapticCue.miss
        : streak % 5 == 0
            ? HapticCue.streak
            : HapticCue.hit;
    unawaited(_haptics.play(cue, intensity: hapticIntensity));
  }

  void _finish() {
    _ticker.stop();
    trails.clear();
    fading.clear();
    flashes.clear();
    final result = engine.buildRecord(
      id: repository.newId(),
      startedAt: _startedAt,
    );
    record = result;
    heat = DrillEngine.heatmap(result.events);
    _publish(force: true);
    unawaited(_save(result));
  }

  Future<void> _save(SessionRecord result) async {
    try {
      await repository.addSession(result);
    } on StorageException catch (error) {
      if (_disposed) return;
      saveError = error.message;
      _publish(force: true);
    }
  }

  void _publish({bool force = false}) {
    frame.value++;
    final next = (
      phase,
      phase == DrillPhase.countdown ? countdownSeconds : secondsLeft,
      hits * 100000 + misses,
    );
    if (force || next != _shown) {
      _shown = next;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _ticker.dispose();
    _lifecycle.dispose();
    frame.dispose();
    super.dispose();
  }
}
