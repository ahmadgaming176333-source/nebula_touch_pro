// Pure Dart. Describes the in-app preview only.
double _num(Object? value, String key, double min, double max) {
  if (value is num && value >= min && value <= max) return value.toDouble();
  throw FormatException('"$key" must be from $min to $max');
}

Map<String, Object?> _object(Object? value, String key) {
  if (value is Map<String, Object?>) return value;
  throw FormatException('"$key" must be an object');
}

final class CrosshairConfig {
  const CrosshairConfig({
    this.length = 10,
    this.thickness = 2,
    this.gap = 4,
    this.outline = 1,
    this.centerDot = true,
    this.bloom = 8,
    this.colorArgb = 0xFF00F5D4,
  });

  factory CrosshairConfig.fromJson(Map<String, Object?> json) {
    final dot = json['centerDot'];
    final color = json['colorArgb'];
    if (dot is! bool) {
      throw const FormatException('"centerDot" must be a boolean');
    }
    if (color is! int || color < 0 || color > 0xFFFFFFFF) {
      throw const FormatException('"colorArgb" is not a colour');
    }
    return CrosshairConfig(
      length: _num(json['length'], 'length', 0, 40),
      thickness: _num(json['thickness'], 'thickness', 1, 8),
      gap: _num(json['gap'], 'gap', 0, 30),
      outline: _num(json['outline'], 'outline', 0, 4),
      bloom: _num(json['bloom'], 'bloom', 0, 30),
      centerDot: dot,
      colorArgb: color,
    );
  }

  final double length;
  final double thickness;
  final double gap;
  final double outline;
  final bool centerDot;

  /// Extra gap at full recoil in the preview.
  final double bloom;
  final int colorArgb;

  double gapAt(double recoil) => gap + bloom * recoil.clamp(0.0, 1.0);

  CrosshairConfig copyWith({
    double? length,
    double? thickness,
    double? gap,
    double? outline,
    bool? centerDot,
    double? bloom,
    int? colorArgb,
  }) =>
      CrosshairConfig(
        length: length ?? this.length,
        thickness: thickness ?? this.thickness,
        gap: gap ?? this.gap,
        outline: outline ?? this.outline,
        centerDot: centerDot ?? this.centerDot,
        bloom: bloom ?? this.bloom,
        colorArgb: colorArgb ?? this.colorArgb,
      );

  Map<String, Object?> toJson() => {
        'length': length,
        'thickness': thickness,
        'gap': gap,
        'outline': outline,
        'centerDot': centerDot,
        'bloom': bloom,
        'colorArgb': colorArgb,
      };
}

enum ClawGrip { thumbs, threeFinger, fourFinger }

/// Position is a 0..1 fraction of the safe area.
final class HudButton {
  const HudButton(this.id, this.label, this.x, this.y);

  factory HudButton.fromJson(Map<String, Object?> json) {
    final id = json['id'];
    final label = json['label'];
    if (id is! String || label is! String) {
      throw const FormatException('HUD button needs "id" and "label"');
    }
    return HudButton(
      id,
      label,
      _num(json['x'], 'x', 0, 1),
      _num(json['y'], 'y', 0, 1),
    );
  }

  final String id;
  final String label;
  final double x;
  final double y;

  Map<String, Object?> toJson() => {'id': id, 'label': label, 'x': x, 'y': y};
}

final class HudConfig {
  HudConfig({
    this.crosshair = const CrosshairConfig(),
    this.grip = ClawGrip.thumbs,
    this.locked = true,
    List<HudButton>? buttons,
  }) : buttons = List.unmodifiable(buttons ?? layoutFor(grip));

  factory HudConfig.fromJson(Map<String, Object?> json) {
    final grip = ClawGrip.values.asNameMap()[json['grip']];
    final locked = json['locked'];
    final buttons = json['buttons'];
    if (grip == null || locked is! bool || buttons is! List) {
      throw const FormatException('Invalid HUD configuration');
    }
    return HudConfig(
      crosshair: CrosshairConfig.fromJson(
        _object(json['crosshair'], 'crosshair'),
      ),
      grip: grip,
      locked: locked,
      buttons: [
        for (final b in buttons) HudButton.fromJson(_object(b, 'button')),
      ],
    );
  }

  final CrosshairConfig crosshair;
  final ClawGrip grip;
  final bool locked;
  final List<HudButton> buttons;

  static List<HudButton> layoutFor(ClawGrip grip) {
    final topLeft = grip != ClawGrip.thumbs;
    final topRight = grip == ClawGrip.fourFinger;
    return [
      const HudButton('move', 'Move', 0.14, 0.72),
      HudButton('fire', 'Fire', topLeft ? 0.12 : 0.86, topLeft ? 0.14 : 0.62),
      HudButton('aim', 'Aim', topRight ? 0.88 : 0.92, topRight ? 0.14 : 0.42),
      const HudButton('jump', 'Jump', 0.90, 0.78),
      const HudButton('crouch', 'Crouch', 0.76, 0.86),
    ];
  }

  HudConfig copyWith({
    CrosshairConfig? crosshair,
    bool? locked,
    List<HudButton>? buttons,
  }) =>
      HudConfig(
        crosshair: crosshair ?? this.crosshair,
        grip: grip,
        locked: locked ?? this.locked,
        buttons: buttons ?? this.buttons,
      );

  HudConfig withGrip(ClawGrip next) =>
      HudConfig(crosshair: crosshair, grip: next, locked: locked);

  HudConfig moveButton(String id, double x, double y) {
    if (locked) return this;
    return copyWith(
      buttons: [
        for (final b in buttons)
          b.id == id
              ? HudButton(id, b.label, x.clamp(0.0, 1.0), y.clamp(0.0, 1.0))
              : b,
      ],
    );
  }

  Map<String, Object?> toJson() => {
        'crosshair': crosshair.toJson(),
        'grip': grip.name,
        'locked': locked,
        'buttons': [for (final b in buttons) b.toJson()],
      };
}
