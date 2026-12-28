import 'package:flutter_test/flutter_test.dart';
import 'package:nebula_touch_pro/core/telemetry.dart';

HitEvent event(bool hit, [int? reaction]) =>
    HitEvent(atMs: 0, x: 0.5, y: 0.5, hit: hit, reactionMs: reaction);

void main() {
  final events = [
    event(true, 200),
    event(true, 300),
    event(false),
    event(true, 400),
  ];

  test('accuracy', () {
    expect(TelemetryMath.accuracyPercent(events), 75);
    expect(TelemetryMath.accuracyPercent(const []), 0);
  });

  test('reaction average and best ignore misses', () {
    final times = TelemetryMath.reactionTimes(events);
    expect(times, [200, 300, 400]);
    expect(TelemetryMath.average(times), 300);
    expect(TelemetryMath.best(times), 200);
    expect(TelemetryMath.average(const []), isNull);
    expect(TelemetryMath.best(const []), isNull);
  });

  test('P95 uses nearest rank and leaves the input unsorted', () {
    final twenty = [for (var i = 20; i >= 1; i--) i * 10];
    expect(TelemetryMath.percentile(twenty, 95), 190);
    expect(twenty.first, 200);
    final hundred = [for (var i = 1; i <= 100; i++) i];
    expect(TelemetryMath.percentile(hundred, 95), 95);
    expect(TelemetryMath.percentile([42], 95), 42);
    expect(TelemetryMath.percentile([], 95), isNull);
    expect(() => TelemetryMath.percentile([1], 0), throwsRangeError);
  });

  test('best and current streak', () {
    expect(TelemetryMath.bestStreak(events), 2);
    expect(TelemetryMath.currentStreak(events), 1);
    expect(TelemetryMath.bestStreak(const []), 0);
  });

  test('drift is the farthest distance from the first touch', () {
    const path = [PointSample(0, 0), PointSample(3, 4), PointSample(1, 0)];
    expect(TelemetryMath.drift(path), 5);
    expect(TelemetryMath.drift(const []), 0);
  });

  test('jitter is zero for steady movement and positive for zigzags', () {
    const straight = [PointSample(0, 0), PointSample(5, 5), PointSample(10, 10)];
    const zigzag = [PointSample(0, 0), PointSample(10, 10), PointSample(20, 0)];
    expect(TelemetryMath.jitter(straight), 0);
    expect(TelemetryMath.jitter(zigzag), 10);
    expect(TelemetryMath.jitter(straight.sublist(0, 2)), 0);
  });

  test('CSV neutralises formulas and quotes separators', () {
    final record = SessionRecord(
      id: '=cmd,1',
      mode: DrillMode.staticTarget,
      startedAt: DateTime.utc(2026),
      durationMs: 1000,
      events: events,
    );
    final lines = SessionRecord.toCsv([record]).split('\r\n');
    expect(lines.first, SessionRecord.csvHeader);
    expect(lines[1], startsWith('"\'=cmd,1",staticTarget,'));
    expect(lines[1], contains(',3,1,75.0,300.0,200,400,2,'));
  });
}
