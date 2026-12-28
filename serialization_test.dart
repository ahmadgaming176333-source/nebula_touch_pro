import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:nebula_touch_pro/core/telemetry.dart';
import 'package:nebula_touch_pro/data/app_repository.dart';
import 'package:nebula_touch_pro/data/backup_codec.dart';
import 'package:nebula_touch_pro/data/storage_adapter.dart';
import 'package:nebula_touch_pro/domain/hud_config.dart';
import 'package:nebula_touch_pro/domain/sensi_profile.dart';

final session = SessionRecord(
  id: 's1',
  mode: DrillMode.burstReflex,
  startedAt: DateTime.utc(2026, 12, 28, 10),
  durationMs: 30000,
  driftPx: 1.5,
  jitterPx: 0.25,
  events: const [
    HitEvent(atMs: 500, x: 0.2, y: 0.4, hit: true, reactionMs: 250),
    HitEvent(atMs: 900, x: 0.9, y: 0.1, hit: false, pointerId: 2),
  ],
);

BackupData sample() => BackupData(
      profiles: SensiProfile.presets,
      sessions: [session],
      hud: HudConfig(grip: ClawGrip.fourFinger, locked: false),
    );

class _ReadOnlyAdapter extends InMemoryStorageAdapter {
  @override
  Future<void> write(String key, String value) async =>
      throw const StorageException('disk full');
}

void main() {
  test('backup survives a JSON round trip', () {
    final original = sample();
    final restored = BackupCodec.decode(BackupCodec.encode(original));
    expect(BackupCodec.toMap(restored), BackupCodec.toMap(original));
    expect(restored.sessions.single.accuracy, 50);
  });

  test('invalid backups are rejected', () {
    Map<String, Object?> copy() =>
        jsonDecode(BackupCodec.encode(sample())) as Map<String, Object?>;
    void rejects(Object? source) => expect(
          () => BackupCodec.decode(jsonEncode(source)),
          throwsFormatException,
        );

    expect(() => BackupCodec.decode('not json'), throwsFormatException);
    rejects(copy()..['app'] = 'other');
    rejects(copy()..['version'] = 99);
    rejects(copy()..['sessions'] = 'none');

    final duplicate = copy();
    final profiles = duplicate['profiles']! as List<Object?>;
    profiles.add(profiles.first);
    rejects(duplicate);

    final range = copy();
    final first = (range['profiles']! as List<Object?>).first!
        as Map<String, Object?>;
    (first['values']! as Map<String, Object?>)['dpi'] = 999999;
    rejects(range);
  });

  test('changes persist and can be undone', () async {
    final storage = InMemoryStorageAdapter();
    final repo = AppRepository(storage);
    await repo.load();
    expect(repo.profiles.length, 4);

    await repo.deleteProfile(repo.profiles.first.id);
    expect(repo.profiles.length, 3);
    final reopened = AppRepository(storage);
    await reopened.load();
    expect(reopened.profiles.length, 3);

    await repo.undo();
    expect(repo.profiles.length, 4);
  });

  test('overlapping changes are all kept', () async {
    final repo = AppRepository(InMemoryStorageAdapter());
    await repo.load();
    final id = repo.profiles.first.id;
    await Future.wait([repo.cloneProfile(id), repo.cloneProfile(id)]);
    expect(repo.profiles.length, 6);
  });

  test('a failed write leaves state unchanged', () async {
    final repo = AppRepository(_ReadOnlyAdapter());
    await repo.load();
    await expectLater(
      repo.addSession(session),
      throwsA(isA<StorageException>()),
    );
    expect(repo.sessions, isEmpty);
    expect(repo.canUndo, isFalse);
  });

  test('unreadable data is not overwritten until reset', () async {
    final storage = InMemoryStorageAdapter({'state': '{broken'});
    final repo = AppRepository(storage);
    await repo.load();
    expect(repo.loadError, isNotNull);
    await expectLater(
      repo.addSession(session),
      throwsA(isA<StorageException>()),
    );
    expect(await storage.read('state'), '{broken');

    await repo.resetAll();
    expect(repo.loadError, isNull);
    await repo.addSession(session);
    expect(repo.sessions.single.id, 's1');
  });

  test('a bad import changes nothing', () async {
    final repo = AppRepository(InMemoryStorageAdapter());
    await repo.load();
    final before = repo.exportBackup();
    await expectLater(repo.importBackup('{}'), throwsFormatException);
    expect(repo.exportBackup(), before);
  });
}
