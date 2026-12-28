// Pure Dart. Builds text only; no image is generated or uploaded.
enum PromptKind {
  headshot('Headshot'),
  logo('Logo');

  const PromptKind(this.label);
  final String label;
}

enum PromptStyle {
  esports(
    'Esports',
    'bold competitive esports art direction, crisp rim light, '
        'high contrast, sharp angular energy shapes',
  ),
  minimalist(
    'Minimalist',
    'minimal flat composition, clean geometry, generous negative space, '
        'two accent colours, one soft light source',
  ),
  cyberpunkNebula(
    'Cyberpunk nebula',
    'cyberpunk atmosphere, deep space nebula backdrop, volumetric haze, '
        'neon reflections, fine film grain',
  );

  const PromptStyle(this.label, this.direction);
  final String label;
  final String direction;
}

abstract final class PromptBuilder {
  static const maxTagLength = 16;

  /// Keeps letters, digits, spaces, underscores and hyphens in any script,
  /// so a gamer tag cannot smuggle extra instructions into the prompt.
  static String sanitizeTag(String raw) {
    final cleaned = raw
        .replaceAll(RegExp(r'[^\p{L}\p{M}\p{N} _-]', unicode: true), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return String.fromCharCodes(cleaned.runes.take(maxTagLength)).trim();
  }

  static String build({
    required PromptKind kind,
    required PromptStyle style,
    String tag = '',
    bool useReferencePhoto = false,
  }) {
    final name = sanitizeTag(tag);
    final subject = switch (kind) {
      PromptKind.headshot => useReferencePhoto
          ? 'Head-and-shoulders portrait of the person in my attached photo, '
              'keeping their facial features and skin tone'
          : 'Head-and-shoulders portrait of an original fictional '
              'player avatar',
      PromptKind.logo => 'Original vector-style emblem logo for a player',
    };
    final lettering = name.isEmpty
        ? 'No text or lettering.'
        : kind == PromptKind.logo
            ? 'Include the name "$name" as clear, correctly spelled lettering.'
            : 'Theme inspired by the name "$name", with no visible text.';
    return [
      '$subject.',
      'Style: ${style.direction}.',
      'Palette: deep navy #050711, cyan #00F5D4, violet #8B5CF6, '
          'rose #FF4D6D.',
      lettering,
      'Square 1:1, centred, readable at small profile-picture size.',
      'No game logos, brand marks, watermarks or recognisable characters.',
    ].join('\n');
  }
}
