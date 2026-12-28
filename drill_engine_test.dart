import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:nebula_touch_pro/core/telemetry.dart';
import 'package:nebula_touch_pro/domain/drill_engine.dart';

DrillEngine engine(
  DrillMode mode, {
  int durationMs = 10000,
  int countdownMs = 0,
}) =>
    DrillEngine(
      mode: mode,
      durationMs: durationMs,
      countdownMs: countdownMs,
      random: math.Random(1),
    )
      ..resize(400, 800)
      ..start();

void main() {
  test('countdown blocks taps and passes leftover time on', () {
    final e = engine(DrillMode.staticTarget, countdownMs: 100);
    expect(e.phase, DrillPhase.countdown);
    expect(e.pointerDown(1, 10, 10), isNull);
    e.tick(150);
    expect(e.phase, DrillPhase.running);
    expect(e.elapsedMs, 50);
  });

  test('hits record reaction time and corner taps miss', () {
    final e = engine(DrillMode.staticTarget)..tick(200);
    final target = e.target!;
    expect(e.pointerDown(1, target.x, target.y, sinceTickMs: 5), isTrue);
    expect(e.events.single.reactionMs, 205);
    expect(e.pointerDown(2, 0, 0), isFalse);
    expect(e.events.last.reactionMs, isNull);
  });

  test('pause freezes time, including during the countdown', () {
    final e = engine(DrillMode.staticTarget, countdownMs: 100)
      ..tick(40)
      ..pause()
      ..tick(5000)
      ..resume();
    expect(e.phase, DrillPhase.countdown);
    expect(e.countdownLeftMs, 60);
    expect(e.elapsedMs, 0);
  });

  test('a drill ends at its duration', () {
    final e = engine(DrillMode.staticTarget, durationMs: 1000)..tick(5000);
    expect(e.phase, DrillPhase.finished);
    expect(e.target, isNull);
    final record = e.buildRecord(id: 'a', startedAt: DateTime.utc(2026));
    expect(record.durationMs, 1000);
  });

  test('shrink ring shrinks, then expires as a miss', () {
    final e = engine(DrillMode.shrinkRing)..tick(750);
    expect(e.target!.radius, closeTo(23, 0.01));
    e.tick(750);
    expect(e.events.single.hit, isFalse);
    expect(e.target!.radius, e.baseRadius);
  });

  test('burst reflex has a gap, then a timed target', () {
    final e = engine(DrillMode.burstReflex);
    expect(e.target, isNull);
    expect(e.pointerDown(1, 200, 400), isFalse);
    e.tick(1201);
    expect(e.target, isNotNull);
    expect(e.events.length, 1);
    e.tick(900);
    expect(e.events.length, 2);
    expect(e.events.last.hit, isFalse);
  });

  test('strafer moves and stays inside the arena', () {
    final e = engine(DrillMode.strafer);
    final startX = e.target!.x;
    e.tick(100);
    expect(e.target!.x, isNot(startX));
    for (var i = 0; i < 500; i++) {
      e.tick(16);
      expect(e.target!.x, inInclusiveRange(36, 364));
    }
  });

  test('pointer paths feed drift into the record', () {
    final e = engine(DrillMode.staticTarget)
      ..pointerDown(1, 0, 0)
      ..pointerMove(1, 3, 4)
      ..pointerUp(1);
    final record = e.buildRecord(id: 'a', startedAt: DateTime.utc(2026));
    expect(record.driftPx, 5);
  });

  test('heatmap counts only hits and clamps the far edge', () {
    const events = [
      HitEvent(atMs: 0, x: 0.1, y: 0.1, hit: true),
      HitEvent(atMs: 0, x: 1, y: 1, hit: true),
      HitEvent(atMs: 0, x: 0.1, y: 0.1, hit: false),
    ];
    expect(DrillEngine.heatmap(events, columns: 2, rows: 2), [1, 0, 0, 1]);
  });
}
