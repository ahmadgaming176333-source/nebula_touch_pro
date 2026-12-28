import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/telemetry.dart';
import '../../core/theme.dart';
import '../../data/app_repository.dart';
import '../../data/storage_adapter.dart';
import '../canvas/session_summary.dart';

/// Session history, analytics and backups.
class ProfilesScreen extends StatelessWidget {
  const ProfilesScreen({super.key, required this.repository});

  final AppRepository repository;

  void _toast(BuildContext context, String message) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _run(
    BuildContext context,
    Future<void> Function() action,
    String done,
  ) async {
    var message = done;
    try {
      await action();
    } on FormatException catch (error) {
      message = 'Not imported. ${error.message}';
    } on StorageException catch (error) {
      message = 'Not saved. ${error.message}';
    }
    if (context.mounted) _toast(context, message);
  }

  Future<bool> _confirm(BuildContext context, String question) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        content: Text(question),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialog).pop(true),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    return yes ?? false;
  }

  Future<void> _copy(BuildContext context, String text, String done) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) _toast(context, done);
  }

  Future<void> _import(BuildContext context, {required bool replace}) async {
    if (replace &&
        !await _confirm(context, 'Replace all data with the copied backup?')) {
      return;
    }
    final clip = await Clipboard.getData(Clipboard.kTextPlain);
    if (!context.mounted) return;
    await _run(
      context,
      () => repository.importBackup(clip?.text ?? '', replace: replace),
      'Backup imported',
    );
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        child: ListenableBuilder(
          listenable: repository,
          builder: (context, _) {
            final sessions = repository.sessions;
            final header = _header(context, sessions);
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: header.length + sessions.length,
                  itemBuilder: (context, i) => i < header.length
                      ? header[i]
                      : _tile(context, sessions[i - header.length]),
                ),
              ),
            );
          },
        ),
      );

  List<Widget> _header(BuildContext context, List<SessionRecord> sessions) {
    final events = [for (final s in sessions) ...s.events];
    final times = TelemetryMath.reactionTimes(events);
    final average = TelemetryMath.average(times);
    final p95 = TelemetryMath.percentile(times, 95);
    return [
      if (repository.loadError != null)
        GlassCard(
          accent: NebulaColors.rose,
          child: Text(
            'Saved data could not be read, so nothing will be written over '
            'it. Reset, or replace it from a backup. '
            '(${repository.loadError})',
          ),
        ),
      GlassCard(
        accent: NebulaColors.cyan,
        child: Text(
          sessions.isEmpty
              ? 'No sessions yet. Finish a drill in the Arena to see results.'
              : '${sessions.length} sessions\n'
                  'Accuracy ${TelemetryMath.accuracyPercent(events).toStringAsFixed(1)}%\n'
                  'Average reaction ${average == null ? 'none' : '${average.round()} ms'}\n'
                  'P95 reaction ${p95 == null ? 'none' : '$p95 ms'}',
        ),
      ),
      Wrap(
        spacing: 8,
        children: [
          TextButton(
            onPressed: repository.canUndo
                ? () => _run(context, repository.undo, 'Last change undone')
                : null,
            child: const Text('Undo'),
          ),
          TextButton(
            onPressed: () => _copy(
              context,
              repository.exportBackup(),
              'Backup JSON copied',
            ),
            child: const Text('Export JSON'),
          ),
          TextButton(
            onPressed: sessions.isEmpty
                ? null
                : () => _copy(context, repository.exportCsv(), 'CSV copied'),
            child: const Text('Export CSV'),
          ),
          TextButton(
            onPressed: () => _import(context, replace: false),
            child: const Text('Merge from clipboard'),
          ),
          TextButton(
            onPressed: () => _import(context, replace: true),
            child: const Text('Replace from clipboard'),
          ),
          TextButton(
            onPressed: sessions.isEmpty
                ? null
                : () async {
                    if (await _confirm(context, 'Clear session history?') &&
                        context.mounted) {
                      await _run(
                        context,
                        repository.clearSessions,
                        'History cleared',
                      );
                    }
                  },
            child: const Text('Clear history'),
          ),
          TextButton(
            onPressed: () async {
              if (await _confirm(
                    context,
                    'Reset profiles, HUD and history to defaults?',
                  ) &&
                  context.mounted) {
                await _run(context, repository.resetAll, 'Data reset');
              }
            },
            child: const Text('Reset all'),
          ),
        ],
      ),
    ];
  }

  Widget _tile(BuildContext context, SessionRecord s) {
    final local = s.startedAt.toLocal().toString().substring(0, 16);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text('${s.mode.label}, ${s.accuracy.toStringAsFixed(1)}%'),
      subtitle: Text(
        '$local\n${s.hits} hits, ${s.misses} misses, '
        'streak ${s.bestStreak}',
      ),
      isThreeLine: true,
      trailing: IconButton(
        tooltip: 'Delete session',
        icon: const Icon(Icons.delete_outline),
        onPressed: () => _run(
          context,
          () => repository.deleteSession(s.id),
          'Session deleted. Use Undo to restore it.',
        ),
      ),
    );
  }
}
