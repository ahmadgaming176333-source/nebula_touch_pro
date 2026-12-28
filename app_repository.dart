import 'package:flutter/foundation.dart';

import '../core/telemetry.dart';
import '../domain/hud_config.dart';
import '../domain/sensi_profile.dart';
import 'backup_codec.dart';
import 'storage_adapter.dart';

/// Single source of truth. State changes only after storage accepts them.
class AppRepository extends ChangeNotifier {
  AppRepository(StorageAdapter adapter) : _store = JsonStore(adapter);

  static const _key = 'state';
  static const maxSessions = 100;
  static const maxUndo = 20;

  final JsonStore _store;
  final List<BackupData> _undo = [];
  BackupData _state = BackupData();
  Future<void> _queue = Future.value();
  bool _loaded = false;
  int _idCounter = 0;

  /// Set when saved data could not be read. Writes are refused until the
  /// user resets or replaces it, so it is never silently overwritten.
  String? loadError;

  List<SensiProfile> get profiles => _state.profiles;
  List<SessionRecord> get sessions => _state.sessions;
  HudConfig get hud => _state.hud ?? HudConfig();
  bool get isLoaded => _loaded;
  bool get canUndo => _undo.isNotEmpty;

  String newId() =>
      '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}-'
      '${_idCounter++}';

  Future<void> load() => _serial(() async {
        _undo.clear();
        loadError = null;
        final defaults = BackupData(
          profiles: SensiProfile.presets,
          hud: HudConfig(),
        );
        try {
          final saved = await _store.load(_key);
          _state = saved == null ? defaults : BackupCodec.fromMap(saved);
        } on FormatException catch (error) {
          _state = defaults;
          loadError = error.message;
        } on StorageException catch (error) {
          _state = defaults;
          loadError = error.message;
        }
        _loaded = true;
        notifyListeners();
      });

  Future<void> saveProfile(SensiProfile profile) => _change((s) {
        final exists = s.profiles.any((p) => p.id == profile.id);
        return _with(
          s,
          profiles: [
            for (final p in s.profiles) p.id == profile.id ? profile : p,
            if (!exists) profile,
          ],
        );
      });

  Future<void> cloneProfile(String id) => _change(
        (s) => _with(
          s,
          profiles: [
            ...s.profiles,
            for (final p in s.profiles)
              if (p.id == id) p.clone(newId()),
          ],
        ),
      );

  Future<void> toggleFavorite(String id) => _change(
        (s) => _with(
          s,
          profiles: [
            for (final p in s.profiles)
              p.id == id ? p.copyWith(favorite: !p.favorite) : p,
          ],
        ),
      );

  Future<void> deleteProfile(String id) => _change(
        (s) => _with(s, profiles: [...s.profiles.where((p) => p.id != id)]),
      );

  Future<void> saveHud(HudConfig hud) => _change((s) => _with(s, hud: hud));

  Future<void> addSession(SessionRecord record) => _change(
        (s) => _with(
          s,
          sessions: [record, ...s.sessions].take(maxSessions).toList(),
        ),
      );

  Future<void> deleteSession(String id) => _change(
        (s) => _with(s, sessions: [...s.sessions.where((r) => r.id != id)]),
      );

  Future<void> clearSessions() => _change((s) => _with(s, sessions: const []));

  String exportBackup() => BackupCodec.encode(_state);

  String exportProfiles() =>
      BackupCodec.encode(BackupData(profiles: _state.profiles));

  String exportCsv() => SessionRecord.toCsv(_state.sessions);

  /// Merge keeps existing items and lets incoming ones win on matching ids.
  Future<void> importBackup(String text, {bool replace = false}) async {
    final incoming = BackupCodec.decode(text);
    await _change(
      (s) {
        final profiles = {
          if (!replace)
            for (final p in s.profiles) p.id: p,
          for (final p in incoming.profiles) p.id: p,
        };
        final sessions = {
          if (!replace)
            for (final r in s.sessions) r.id: r,
          for (final r in incoming.sessions) r.id: r,
        }.values.toList()
          ..sort((a, b) => b.startedAt.compareTo(a.startedAt));
        return BackupData(
          profiles: profiles.values.toList(),
          sessions: sessions.take(maxSessions).toList(),
          hud: incoming.hud ?? (replace ? HudConfig() : s.hud),
        );
      },
      overwriteUnreadable: replace,
    );
  }

  Future<void> resetAll() => _change(
        (_) => BackupData(profiles: SensiProfile.presets, hud: HudConfig()),
        overwriteUnreadable: true,
      );

  Future<void> undo() => _serial(() async {
        if (_undo.isEmpty) return;
        final previous = _undo.last;
        await _persist(previous);
        _undo.removeLast();
        _state = previous;
        notifyListeners();
      });

  BackupData _with(
    BackupData base, {
    List<SensiProfile>? profiles,
    List<SessionRecord>? sessions,
    HudConfig? hud,
  }) =>
      BackupData(
        profiles: profiles ?? base.profiles,
        sessions: sessions ?? base.sessions,
        hud: hud ?? base.hud,
      );

  Future<void> _change(
    BackupData Function(BackupData current) build, {
    bool overwriteUnreadable = false,
  }) =>
      _serial(() async {
        if (!_loaded) throw StateError('Call load() before changing data');
        if (loadError != null && !overwriteUnreadable) {
          throw const StorageException(
            'Saved data is unreadable. Reset or replace it before saving.',
          );
        }
        final next = build(_state);
        await _persist(next);
        // Defaults shown after a failed load are not worth undoing to.
        if (loadError == null) {
          _undo.add(_state);
          if (_undo.length > maxUndo) _undo.removeAt(0);
        }
        loadError = null;
        _state = next;
        notifyListeners();
      });

  Future<void> _persist(BackupData data) =>
      _store.save(_key, BackupCodec.toMap(data));

  /// Runs operations one at a time so overlapping taps cannot lose writes.
  Future<void> _serial(Future<void> Function() operation) {
    final result = _queue.then((_) => operation());
    _queue = result.catchError((Object _) {});
    return result;
  }
}
