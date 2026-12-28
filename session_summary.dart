import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/telemetry.dart';
import '../../core/theme.dart';

extension DrillModeLabel on DrillMode {
  String get label => switch (this) {
        DrillMode.staticTarget => 'Static',
        DrillMode.strafer => 'Strafer',
        DrillMode.shrinkRing => 'Shrink ring',
        DrillMode.burstReflex => 'Burst reflex',
      };
}

/// Resolves to true when the player asks for another round.
Future<bool> showSessionSummary(
  BuildContext context,
  SessionRecord record,
) async {
  final again = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => SessionSummarySheet(record: record),
  );
  return again ?? false;
}

class SessionSummarySheet extends StatefulWidget {
  const SessionSummarySheet({super.key, required this.record});

  final SessionRecord record;

  @override
  State<SessionSummarySheet> createState() => _SessionSummarySheetState();
}

class _SessionSummarySheetState extends State<SessionSummarySheet> {
  bool _copied = false;

  Future<void> _copy() async {
    await Clipboard.setData(
      ClipboardData(text: SessionRecord.toCsv([widget.record])),
    );
    if (mounted) setState(() => _copied = true);
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.record;
    String ms(num? value) => value == null ? 'None' : '${value.round()} ms';
    final stats = <(String, String)>[
      ('Accuracy', '${r.accuracy.toStringAsFixed(1)}%'),
      ('Hits / misses', '${r.hits} / ${r.misses}'),
      ('Best streak', '${r.bestStreak}'),
      ('Average reaction', ms(r.averageReactionMs)),
      ('Best reaction', ms(r.bestReactionMs)),
      ('P95 reaction', ms(r.p95ReactionMs)),
      ('Drift', '${r.driftPx.toStringAsFixed(1)} px'),
      ('Jitter', '${r.jitterPx.toStringAsFixed(2)} px'),
    ];
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${r.mode.label} drill',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            for (final (name, value) in stats)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Expanded(child: Text(name)),
                    Text(
                      value,
                      style: NebulaStyles.numeric.copyWith(fontSize: 18),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Play again'),
            ),
            TextButton(
              onPressed: _copy,
              child: Text(_copied ? 'Copied' : 'Copy CSV'),
            ),
          ],
        ),
      ),
    );
  }
}
