// Pure Dart. Time only advances through tick(), so tests are deterministic.
import 'dart:math' as math;

import '../core/telemetry.dart';

enum DrillPhase { idle, countdown, running, paused, finished }

final class DrillTarget {
  DrillTarget(this.x, this.y, this.radius, this.spawnedAtMs, this.velocityX);
  double x;
  double y;
  double radius;
  final int spawnedAtMs;
  double velocityX;
}

class DrillEngine {
  DrillEngine({
    required this.mode,
    this.durationMs = 30000,
    this.countdownMs = 3000,
    this.baseRadius = 36,
    math.Random? random,
  }) : _random = random ?? math.Random();

  static const shrinkLifeMs = 1500;
  static const burstLifeMs = 900;
  static const minRadius = 10.0;
  static const strafeSpeed = 180.0; // logical px per second

  final DrillMode mode;
  final int durationMs;
  final int countdownMs;
  final double baseRadius;
  final math.Random _random;

  double width = 0;
  double height = 0;
  DrillPhase phase = DrillPhase.idle;
  DrillPhase _resumeTo = DrillPhase.running;
  int countdownLeftMs = 0;
  int elapsedMs = 0;
  int _nextSpawnAtMs = 0;
  DrillTarget? target;

  final List<HitEvent> _events = [];
  final Map<int, List<PointSample>> _paths = {};
  double _driftSum = 0;
  double _jitterSum = 0;
  int _pathCount = 0;

  List<HitEvent> get events => List.unmodifiable(_events);
  int get remainingMs => math.max(0, durationMs - elapsedMs);

  void resize(double newWidth, double newHeight) {
    width = newWidth;
    height = newHeight;
    final t = target;
    if (t != null) {
      t.x = _clampAxis(t.x, width);
      t.y = _clampAxis(t.y, height);
    }
  }

  double _clampAxis(double value, double size) => size <= baseRadius * 2
      ? size / 2
      : value.clamp(baseRadius, size - baseRadius);

  void start() {
    _events.clear();
    _paths.clear();
    _driftSum = _jitterSum = 0;
    _pathCount = 0;
    elapsedMs = 0;
    _nextSpawnAtMs = 0;
    target = null;
    countdownLeftMs = countdownMs;
    phase = DrillPhase.countdown;
    if (countdownMs <= 0) _beginRunning();
  }

  void pause() {
    if (phase != DrillPhase.running && phase != DrillPhase.countdown) return;
    _resumeTo = phase;
    phase = DrillPhase.paused;
    _closeAllPaths();
  }

  void resume() {
    if (phase == DrillPhase.paused) phase = _resumeTo;
  }

  void tick(int dtMs) {
    var left = math.max(0, dtMs);
    if (phase == DrillPhase.countdown) {
      final used = math.min(left, countdownLeftMs);
      countdownLeftMs -= used;
      left -= used;
      if (countdownLeftMs == 0) _beginRunning();
    }
    // Small steps keep expiry and movement correct after a dropped frame.
    while (left > 0 && phase == DrillPhase.running) {
      final step = math.min(math.min(left, 8), remainingMs);
      left -= step;
      elapsedMs += step;
      _advance(step);
      if (remainingMs == 0) _finish();
    }
  }

  void _beginRunning() {
    phase = DrillPhase.running;
    if (mode == DrillMode.burstReflex) {
      _scheduleBurst();
    } else {
      _spawn();
    }
  }

  void _scheduleBurst() {
    target = null;
    _nextSpawnAtMs = elapsedMs + 400 + _random.nextInt(801);
  }

  void _spawn() {
    double pick(double size) => _clampAxis(
          baseRadius + _random.nextDouble() * (size - baseRadius * 2),
          size,
        );
    final direction = _random.nextBool() ? 1.0 : -1.0;
    target = DrillTarget(
      pick(width),
      pick(height),
      baseRadius,
      elapsedMs,
      mode == DrillMode.strafer ? strafeSpeed * direction : 0,
    );
  }

  void _advance(int stepMs) {
    final t = target;
    if (t == null) {
      if (mode == DrillMode.burstReflex && elapsedMs >= _nextSpawnAtMs) {
        _spawn();
      }
      return;
    }
    final age = elapsedMs - t.spawnedAtMs;
    switch (mode) {
      case DrillMode.staticTarget:
        break;
      case DrillMode.strafer:
        t.x += t.velocityX * stepMs / 1000;
        if (t.x <= t.radius || t.x >= width - t.radius) {
          t.velocityX = -t.velocityX;
          t.x = _clampAxis(t.x, width);
        }
      case DrillMode.shrinkRing:
        final progress = math.min(1.0, age / shrinkLifeMs);
        t.radius = baseRadius - (baseRadius - minRadius) * progress;
        if (age >= shrinkLifeMs) _expire(t);
      case DrillMode.burstReflex:
        if (age >= burstLifeMs) _expire(t);
    }
  }

  void _expire(DrillTarget t) {
    _record(t.x, t.y, hit: false, pointerId: 0);
    mode == DrillMode.burstReflex ? _scheduleBurst() : _spawn();
  }

  void _record(
    double x,
    double y, {
    required bool hit,
    required int pointerId,
    int? reactionMs,
  }) {
    _events.add(HitEvent(
      atMs: elapsedMs,
      x: width > 0 ? (x / width).clamp(0.0, 1.0) : 0,
      y: height > 0 ? (y / height).clamp(0.0, 1.0) : 0,
      hit: hit,
      reactionMs: reactionMs,
      pointerId: pointerId,
    ));
  }

  /// Returns true for a hit, false for a miss, null when not running.
  /// [sinceTickMs] is time elapsed since the last tick.
  bool? pointerDown(int pointerId, double x, double y, {int sinceTickMs = 0}) {
    if (phase != DrillPhase.running) return null;
    _paths[pointerId] = [PointSample(x, y)];
    final t = target;
    final hit =
        t != null && PointSample(x, y).distanceTo(PointSample(t.x, t.y)) <= t.radius;
    _record(
      x,
      y,
      hit: hit,
      pointerId: pointerId,
      reactionMs: hit
          ? elapsedMs - t.spawnedAtMs + math.max(0, sinceTickMs)
          : null,
    );
    if (hit) mode == DrillMode.burstReflex ? _scheduleBurst() : _spawn();
    return hit;
  }

  void pointerMove(int pointerId, double x, double y) =>
      _paths[pointerId]?.add(PointSample(x, y));

  void pointerUp(int pointerId) {
    final path = _paths.remove(pointerId);
    if (path == null) return;
    _driftSum += TelemetryMath.drift(path);
    _jitterSum += TelemetryMath.jitter(path);
    _pathCount++;
  }

  void _closeAllPaths() => _paths.keys.toList().forEach(pointerUp);

  void _finish() {
    _closeAllPaths();
    target = null;
    phase = DrillPhase.finished;
  }

  SessionRecord buildRecord({required String id, required DateTime startedAt}) {
    _closeAllPaths();
    return SessionRecord(
      id: id,
      mode: mode,
      startedAt: startedAt,
      durationMs: elapsedMs,
      events: _events,
      driftPx: _pathCount == 0 ? 0 : _driftSum / _pathCount,
      jitterPx: _pathCount == 0 ? 0 : _jitterSum / _pathCount,
    );
  }

  /// Row-major counts of hits per zone.
  static List<int> heatmap(
    Iterable<HitEvent> events, {
    int columns = 6,
    int rows = 10,
  }) {
    final cells = List<int>.filled(columns * rows, 0);
    for (final e in events) {
      if (!e.hit) continue;
      final c = (e.x * columns).floor().clamp(0, columns - 1);
      final r = (e.y * rows).floor().clamp(0, rows - 1);
      cells[r * columns + c]++;
    }
    return cells;
  }
}
