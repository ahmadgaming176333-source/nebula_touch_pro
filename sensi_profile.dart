// Pure Dart. These values are saved notes; nothing here changes OS or game settings.
enum SensiField {
  dpi('DPI', 100, 2000),
  general('General', 0, 200),
  redDot('Red Dot', 0, 200),
  scope2x('2x Scope', 0, 200),
  scope4x('4x Scope', 0, 200),
  sniper('Sniper', 0, 200),
  gyro('Gyro', 0, 300),
  ads('ADS', 0, 200);

  const SensiField(this.label, this.min, this.max);
  final String label;
  final int min;
  final int max;
}

final class SensiProfile {
  SensiProfile({
    required this.id,
    required this.name,
    required Map<SensiField, int> values,
    this.hapticIntensity = 0.6,
    this.favorite = false,
  }) : values = Map.unmodifiable({
          for (final f in SensiField.values)
            f: (values[f] ?? f.min).clamp(f.min, f.max),
        });

  factory SensiProfile.fromJson(Map<String, Object?> json) {
    final id = json['id'];
    final name = json['name'];
    final raw = json['values'];
    final haptic = json['hapticIntensity'];
    final favorite = json['favorite'];
    if (id is! String || id.isEmpty) {
      throw const FormatException('Profile "id" is missing');
    }
    if (name is! String || name.trim().isEmpty || name.length > 40) {
      throw const FormatException('Profile name must be 1 to 40 characters');
    }
    if (raw is! Map<String, Object?>) {
      throw const FormatException('Profile "values" must be an object');
    }
    if (haptic is! num || haptic < 0 || haptic > 1) {
      throw const FormatException('"hapticIntensity" must be from 0 to 1');
    }
    if (favorite is! bool) {
      throw const FormatException('"favorite" must be a boolean');
    }
    final values = <SensiField, int>{};
    for (final f in SensiField.values) {
      final v = raw[f.name];
      if (v is! int || v < f.min || v > f.max) {
        throw FormatException('${f.label} must be ${f.min} to ${f.max}');
      }
      values[f] = v;
    }
    return SensiProfile(
      id: id,
      name: name,
      values: values,
      hapticIntensity: haptic.toDouble(),
      favorite: favorite,
    );
  }

  final String id;
  final String name;
  final Map<SensiField, int> values;
  final double hapticIntensity;
  final bool favorite;

  int operator [](SensiField field) => values[field]!;

  /// Scope value relative to General, for comparing recoil-control balance.
  double? ratioToGeneral(SensiField field) {
    final general = this[SensiField.general];
    return general == 0 ? null : this[field] / general;
  }

  SensiProfile copyWith({
    String? id,
    String? name,
    Map<SensiField, int>? values,
    double? hapticIntensity,
    bool? favorite,
  }) =>
      SensiProfile(
        id: id ?? this.id,
        name: name ?? this.name,
        values: {...this.values, ...?values},
        hapticIntensity: hapticIntensity ?? this.hapticIntensity,
        favorite: favorite ?? this.favorite,
      );

  SensiProfile clone(String newId) {
    final base = name.length > 35 ? name.substring(0, 35) : name;
    return copyWith(id: newId, name: '$base copy', favorite: false);
  }

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'values': {for (final e in values.entries) e.key.name: e.value},
        'hapticIntensity': hapticIntensity,
        'favorite': favorite,
      };

  String toClipboardText() => [
        'Nebula profile: $name',
        for (final f in SensiField.values) '${f.label}: ${this[f]}',
      ].join('\n');

  static SensiProfile _preset(String id, String name, List<int> v) =>
      SensiProfile(
        id: id,
        name: name,
        values: {
          for (var i = 0; i < SensiField.values.length; i++)
            SensiField.values[i]: v[i],
        },
      );

  /// Starting points for experimenting, not measured optimums.
  /// Order: DPI, General, Red Dot, 2x, 4x, Sniper, Gyro, ADS.
  static final List<SensiProfile> presets = List.unmodifiable([
    _preset('preset-rush', 'Rush', [480, 120, 110, 100, 90, 60, 140, 110]),
    _preset('preset-balanced', 'Balanced', [440, 100, 90, 85, 75, 50, 100, 90]),
    _preset('preset-precision', 'Precision', [400, 80, 70, 65, 55, 35, 70, 70]),
    _preset('preset-claw', 'Claw Pro', [460, 110, 100, 90, 80, 55, 120, 100]),
  ]);
}
