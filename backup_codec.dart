// Pure Dart. One validated format for both on-device state and import/export.
import 'dart:convert';

import '../core/telemetry.dart';
import '../domain/hud_config.dart';
import '../domain/sensi_profile.dart';

final class BackupData {
  BackupData({
    List<SensiProfile> profiles = const [],
    List<SessionRecord> sessions = const [],
    this.hud,
  })  : profiles = List.unmodifiable(profiles),
        sessions = List.unmodifiable(sessions);

  final List<SensiProfile> profiles;
  final List<SessionRecord> sessions;

  /// Null when a backup carries no HUD layout.
  final HudConfig? hud;
}

abstract final class BackupCodec {
  static const appId = 'nebula_touch_pro';
  static const version = 1;
  static const maxImportLength = 10 * 1024 * 1024;

  static Map<String, Object?> toMap(BackupData data) => {
        'app': appId,
        'version': version,
        'profiles': [for (final p in data.profiles) p.toJson()],
        'sessions': [for (final s in data.sessions) s.toJson()],
        'hud': data.hud?.toJson(),
      };

  static String encode(BackupData data) =>
      const JsonEncoder.withIndent('  ').convert(toMap(data));

  /// Throws FormatException for anything invalid; never returns partial data.
  static BackupData decode(String text) {
    if (text.length > maxImportLength) {
      throw const FormatException('Backup is larger than 10 MB');
    }
    return fromMap(jsonDecode(text));
  }

  static BackupData fromMap(Object? source) {
    if (source is! Map<String, Object?> || source['app'] != appId) {
      throw const FormatException('This is not a Nebula backup');
    }
    if (source['version'] != version) {
      throw const FormatException('Unsupported backup version');
    }
    final profiles = _list(source, 'profiles', SensiProfile.fromJson);
    final sessions = _list(source, 'sessions', SessionRecord.fromJson);
    _requireUnique(profiles.map((p) => p.id), 'profile');
    _requireUnique(sessions.map((s) => s.id), 'session');
    final hud = source['hud'];
    if (hud != null && hud is! Map<String, Object?>) {
      throw const FormatException('"hud" must be an object');
    }
    return BackupData(
      profiles: profiles,
      sessions: sessions,
      hud: hud is Map<String, Object?> ? HudConfig.fromJson(hud) : null,
    );
  }

  static List<T> _list<T>(
    Map<String, Object?> source,
    String key,
    T Function(Map<String, Object?>) parse,
  ) {
    final raw = source[key];
    if (raw is! List) throw FormatException('"$key" must be a list');
    return [
      for (final item in raw)
        if (item is Map<String, Object?>)
          parse(item)
        else
          throw FormatException('Every entry in "$key" must be an object'),
    ];
  }

  static void _requireUnique(Iterable<String> ids, String kind) {
    final seen = <String>{};
    for (final id in ids) {
      if (!seen.add(id)) throw FormatException('Duplicate $kind id: $id');
    }
  }
}
