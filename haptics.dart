import 'package:flutter/services.dart';

enum HapticCue {
  hit(0.6),
  miss(0.9),
  streak(1.0);

  const HapticCue(this.weight);
  final double weight;
}

enum HapticLevel { none, selection, light, medium, heavy }

/// Flutter exposes fixed impact types rather than amplitude, so a profile's
/// intensity (0..1) picks the nearest type.
class Haptics {
  Haptics({this.minGap = const Duration(milliseconds: 35)});

  final Duration minGap;
  final Stopwatch _sinceLast = Stopwatch();

  static HapticLevel levelFor(HapticCue cue, double intensity) {
    if (!intensity.isFinite || intensity <= 0) return HapticLevel.none;
    final strength = intensity.clamp(0.0, 1.0) * cue.weight;
    if (strength < 0.25) return HapticLevel.selection;
    if (strength < 0.45) return HapticLevel.light;
    if (strength < 0.75) return HapticLevel.medium;
    return HapticLevel.heavy;
  }

  Future<void> play(HapticCue cue, {required double intensity}) async {
    final level = levelFor(cue, intensity);
    if (level == HapticLevel.none) return;
    if (_sinceLast.isRunning && _sinceLast.elapsed < minGap) return;
    _sinceLast
      ..reset()
      ..start();
    try {
      switch (level) {
        case HapticLevel.none:
          return;
        case HapticLevel.selection:
          await HapticFeedback.selectionClick();
        case HapticLevel.light:
          await HapticFeedback.lightImpact();
        case HapticLevel.medium:
          await HapticFeedback.mediumImpact();
        case HapticLevel.heavy:
          await HapticFeedback.heavyImpact();
      }
    } on PlatformException {
      // Haptics are optional; a device without them must not break a drill.
    } on MissingPluginException {
      // Same for hosts with no haptic channel.
    }
  }
}
