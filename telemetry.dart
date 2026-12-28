// Pure Dart: no Flutter imports.
import 'dart:math' as math;

enum DrillMode { staticTarget, strafer, shrinkRing, burstReflex }

double _readDouble(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is num && value.isFinite) return value.toDouble();
  throw FormatException('"$key" must be a finite number');
}

int _readInt(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is int && value >= 0) return value;
  throw FormatException('"$key" must be a non-negative integer');
}

/// One resolved target attempt. Coordinates are normalised to 0..1.
final class HitEvent {
  const HitEvent({
    required this.atMs,
    required this.x,
    required this.y,
    required this.hit,
    this.reactionMs,
    this.pointerId = 0,
  });

  factory HitEvent.fromJson(Map<String, Object?> json) {
    final hit = json['hit'];
    if (hit is! bool) throw const FormatException('"hit" must be a boolean');
    return HitEvent(
      atMs: _readInt(json, 'atMs'),
      x: _readDouble(json, 'x'),
      y: _readDouble(json, 'y'),
      hit: hit,
      reactionMs:
          json['reactionMs'] == null ? null : _readInt(json, 'reactionMs'),
      pointerId: _readInt(json, 'pointerId'),
    );
  }

  /// Milliseconds since the session started (pauses excluded).
  final int atMs;
  final double x;
  final double y;
  final bool hit;
  final int? reactionMs;
  final int pointerId;

  Map<String, Object?> toJson() => {
        'atMs': atMs,
        'x': x,
        'y': y,
        'hit': hit,
        'reactionMs': reactionMs,
        'pointerId': pointerId,
      };
}

final class PointSample {
  const PointSample(this.x, this.y);
  final double x;
  final double y;

  double distanceTo(PointSample other) {
    final dx = x - other.x;
    final dy = y - other.y;
    return math.sqrt(dx * dx + dy * dy);
  }
}

abstract final class TelemetryMath {
  static double accuracyPercent(Iterable<HitEvent> events) {
    var total = 0;
    var hits = 0;
    for (final event in events) {
      total++;
      if (event.hit) hits++;
    }
    return total == 0 ? 0 : hits * 100 / total;
  }

  static List<int> reactionTimes(Iterable<HitEvent> events) => [
        for (final e in events)
          if (e.hit && e.reactionMs != null) e.reactionMs!,
      ];

  static double? average(List<int> values) => values.isEmpty
      ? null
      : values.fold<int>(0, (sum, v) => sum + v) / values.length;

  static int? best(List<int> values) =>
      values.isEmpty ? null : values.reduce(math.min);

  /// Nearest-rank percentile, with [percent] in 1..100.
  static int? percentile(List<int> values, int percent) {
    if (percent < 1 || percent > 100) {
      throw RangeError.range(percent, 1, 100, 'percent');
    }
    if (values.isEmpty) return null;
    final sorted = [...values]..sort();
    // Integer ceiling avoids floating-point rank errors.
    final rank = (percent * sorted.length + 99) ~/ 100;
    return sorted[rank - 1];
  }

  static int bestStreak(Iterable<HitEvent> events) {
    var run = 0;
    var record = 0;
    for (final event in events) {
      run = event.hit ? run + 1 : 0;
      record = math.max(record, run);
    }
    return record;
  }

  static int currentStreak(Iterable<HitEvent> events) {
    var run = 0;
    for (final event in events) {
      run = event.hit ? run + 1 : 0;
    }
    return run;
  }

  /// Farthest distance a pointer moved from where it first touched.
  static double drift(List<PointSample> path) {
    var farthest = 0.0;
    for (final point in path) {
      farthest = math.max(farthest, path.first.distanceTo(point));
    }
    return farthest;
  }

  /// Mean distance of each sample from the midpoint of its neighbours.
  /// Evenly spaced straight movement scores 0; shaky movement scores higher.
  static double jitter(List<PointSample> path) {
    if (path.length < 3) return 0;
    var sum = 0.0;
    for (var i = 1; i < path.length - 1; i++) {
      final mid = PointSample(
        (path[i - 1].x + path[i + 1].x) / 2,
        (path[i - 1].y + path[i + 1].y) / 2,
      );
      sum += path[i].distanceTo(mid);
    }
    return sum / (path.length - 2);
  }
}

/// A finished drill. Derived stats are computed, never stored.
final class SessionRecord {
  SessionRecord({
    required this.id,
    required this.mode,
    required this.startedAt,
    required this.durationMs,
    required List<HitEvent> events,
    this.driftPx = 0,
    this.jitterPx = 0,
  }) : events = List.unmodifiable(events);

  factory SessionRecord.fromJson(Map<String, Object?> json) {
    final id = json['id'];
    final mode = DrillMode.values.asNameMap()[json['mode']];
    final started = json['startedAt'];
    final startedAt = started is String ? DateTime.tryParse(started) : null;
    final events = json['events'];
    if (id is! String || id.isEmpty) {
      throw const FormatException('Session "id" is missing');
    }
    if (mode == null) throw const FormatException('Unknown drill mode');
    if (startedAt == null) throw const FormatException('Invalid "startedAt"');
    if (events is! List) {
      throw const FormatException('"events" must be a list');
    }
    return SessionRecord(
      id: id,
      mode: mode,
      startedAt: startedAt,
      durationMs: _readInt(json, 'durationMs'),
      driftPx: _readDouble(json, 'driftPx'),
      jitterPx: _readDouble(json, 'jitterPx'),
      events: [
        for (final e in events)
          if (e is Map<String, Object?>)
            HitEvent.fromJson(e)
          else
            throw const FormatException('Each event must be an object'),
      ],
    );
  }

  final String id;
  final DrillMode mode;
  final DateTime startedAt;
  final int durationMs;
  final List<HitEvent> events;
  final double driftPx;
  final double jitterPx;

  int get hits => events.where((e) => e.hit).length;
  int get misses => events.length - hits;
  double get accuracy => TelemetryMath.accuracyPercent(events);
  int get bestStreak => TelemetryMath.bestStreak(events);
  double? get averageReactionMs =>
      TelemetryMath.average(TelemetryMath.reactionTimes(events));
  int? get bestReactionMs =>
      TelemetryMath.best(TelemetryMath.reactionTimes(events));
  int? get p95ReactionMs =>
      TelemetryMath.percentile(TelemetryMath.reactionTimes(events), 95);

  Map<String, Object?> toJson() => {
        'id': id,
        'mode': mode.name,
        'startedAt': startedAt.toIso8601String(),
        'durationMs': durationMs,
        'driftPx': driftPx,
        'jitterPx': jitterPx,
        'events': [for (final e in events) e.toJson()],
      };

  static const csvHeader = 'id,mode,startedAt,durationMs,hits,misses,'
      'accuracy,avgMs,bestMs,p95Ms,bestStreak,driftPx,jitterPx';

  String toCsvRow() => [
        _csvCell(id),
        mode.name,
        startedAt.toIso8601String(),
        durationMs,
        hits,
        misses,
        accuracy.toStringAsFixed(1),
        averageReactionMs?.toStringAsFixed(1) ?? '',
        bestReactionMs ?? '',
        p95ReactionMs ?? '',
        bestStreak,
        driftPx.toStringAsFixed(2),
        jitterPx.toStringAsFixed(2),
      ].join(',');

  static String toCsv(Iterable<SessionRecord> sessions) =>
      [csvHeader, for (final s in sessions) s.toCsvRow()].join('\r\n');

  /// Quotes separators and neutralises spreadsheet formulas.
  static String _csvCell(String value) {
    final safe = value.startsWith(RegExp(r'[=+\-@\t\r]')) ? "'$value" : value;
    if (!safe.contains(RegExp('[",\r\n]'))) return safe;
    return '"${safe.replaceAll('"', '""')}"';
  }
}
