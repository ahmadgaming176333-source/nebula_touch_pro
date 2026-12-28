import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../data/app_repository.dart';
import '../../data/storage_adapter.dart';
import '../../domain/sensi_profile.dart';
import 'compare_view.dart';

class SensiScreen extends StatefulWidget {
  const SensiScreen({super.key, required this.repository});

  final AppRepository repository;

  @override
  State<SensiScreen> createState() => _SensiScreenState();
}

class _SensiScreenState extends State<SensiScreen> {
  String? _selectedId;

  /// Unsaved edits of the selected profile.
  SensiProfile? _draft;

  AppRepository get _repo => widget.repository;

  void _toast(String message, {VoidCallback? onUndo}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          duration: const Duration(seconds: 4),
          action: onUndo == null
              ? null
              : SnackBarAction(label: 'Undo', onPressed: onUndo),
        ),
      );
  }

  Future<bool> _attempt(Future<void> Function() action) async {
    try {
      await action();
      return true;
    } on FormatException catch (error) {
      _toast('Not imported. ${error.message}');
    } on StorageException catch (error) {
      _toast('Not saved. ${error.message}');
    }
    return false;
  }

  Future<void> _copy(String text, String message) async {
    await Clipboard.setData(ClipboardData(text: text));
    _toast(message);
  }

  Future<String?> _ask(String title, {String initial = '', int lines = 1}) =>
      showDialog<String>(
        context: context,
        builder: (_) =>
            _TextDialog(title: title, initial: initial, lines: lines),
      );

  Future<void> _rename(SensiProfile profile) async {
    final entered = await _ask('Profile name', initial: profile.name);
    if (entered == null || entered.trim().isEmpty || !mounted) return;
    // Trim whole characters to the same 40-unit limit that loading enforces.
    final runes = entered.trim().runes.toList();
    while (String.fromCharCodes(runes).length > 40) {
      runes.removeLast();
    }
    final name = String.fromCharCodes(runes);
    setState(() => _draft = profile.copyWith(name: name));
  }

  Future<void> _import() async {
    final text = await _ask('Paste profile JSON', lines: 8);
    if (text == null || text.trim().isEmpty) return;
    if (await _attempt(() => _repo.importBackup(text)) && mounted) {
      setState(() => _draft = null);
      _toast('Profiles imported');
    }
  }

  Future<void> _delete(SensiProfile profile) async {
    if (await _attempt(() => _repo.deleteProfile(profile.id))) {
      _toast(
        'Deleted ${profile.name}',
        onUndo: () => _attempt(_repo.undo),
      );
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        child: ListenableBuilder(
          listenable: _repo,
          builder: (context, _) => Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: _content(),
              ),
            ),
          ),
        ),
      );

  List<Widget> _content() {
    final profiles = _repo.profiles;
    final importButton = TextButton(
      onPressed: _import,
      child: const Text('Import JSON'),
    );
    if (profiles.isEmpty) {
      return [
        const Text('No profiles yet. Add a preset to start.'),
        for (final preset in SensiProfile.presets)
          TextButton(
            onPressed: () => _attempt(() => _repo.saveProfile(preset)),
            child: Text('Add ${preset.name}'),
          ),
        importButton,
      ];
    }
    final saved = profiles.firstWhere(
      (p) => p.id == _selectedId,
      orElse: () => profiles.first,
    );
    final dirty = _draft?.id == saved.id;
    final current = dirty ? _draft! : saved;
    void edit(SensiProfile next) => setState(() => _draft = next);

    return [
      DropdownButton<String>(
        value: saved.id,
        isExpanded: true,
        items: [
          for (final p in profiles)
            DropdownMenuItem(
              value: p.id,
              child: Text(
                p.favorite ? '★ ${p.name}' : p.name,
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
        onChanged: (id) => setState(() {
          _selectedId = id;
          _draft = null;
        }),
      ),
      Wrap(
        children: [
          IconButton(
            tooltip: saved.favorite ? 'Remove favorite' : 'Favorite',
            icon: Icon(saved.favorite ? Icons.star : Icons.star_border),
            onPressed: () => _attempt(() => _repo.toggleFavorite(saved.id)),
          ),
          IconButton(
            tooltip: 'Rename',
            icon: const Icon(Icons.edit),
            onPressed: () => _rename(current),
          ),
          IconButton(
            tooltip: 'Clone',
            icon: const Icon(Icons.copy_all),
            onPressed: () => _attempt(() => _repo.cloneProfile(saved.id)),
          ),
          IconButton(
            tooltip: 'Delete',
            icon: const Icon(Icons.delete_outline),
            onPressed: () => _delete(saved),
          ),
          IconButton(
            tooltip: 'Compare',
            icon: const Icon(Icons.compare_arrows),
            onPressed: profiles.length < 2
                ? null
                : () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => CompareView(profiles: profiles),
                      ),
                    ),
          ),
        ],
      ),
      Wrap(
        spacing: 8,
        children: [
          for (final preset in SensiProfile.presets)
            ActionChip(
              label: Text(preset.name),
              onPressed: () =>
                  edit(current.copyWith(values: preset.values)),
            ),
        ],
      ),
      const SizedBox(height: 12),
      GlassCard(
        child: Column(
          children: [
            for (final f in SensiField.values)
              _slider(
                f.label,
                '${current[f]}',
                current[f].toDouble(),
                f.min.toDouble(),
                f.max.toDouble(),
                f.max - f.min,
                (v) => edit(current.copyWith(values: {f: v.round()})),
              ),
            _slider(
              'Haptic strength',
              '${(current.hapticIntensity * 100).round()}%',
              current.hapticIntensity,
              0,
              1,
              20,
              (v) => edit(current.copyWith(hapticIntensity: v)),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      FilledButton(
        onPressed: !dirty
            ? null
            : () async {
                final next = current.copyWith(favorite: saved.favorite);
                if (await _attempt(() => _repo.saveProfile(next)) && mounted) {
                  setState(() => _draft = null);
                  _toast('Profile saved');
                }
              },
        child: const Text('Save changes'),
      ),
      TextButton(
        onPressed: () => _copy(current.toClipboardText(), 'Settings copied'),
        child: const Text('Copy settings as text'),
      ),
      TextButton(
        onPressed: () => _copy(
          _repo.exportProfiles(),
          'All saved profiles copied as JSON',
        ),
        child: const Text('Export JSON'),
      ),
      importButton,
      const Text(
        'These values are notes for you. This app does not change your '
        'phone or game settings.',
        style: TextStyle(color: NebulaColors.muted),
      ),
    ];
  }

  /// Slider for speed, with step buttons for exact values.
  Widget _slider(
    String label,
    String text,
    double value,
    double min,
    double max,
    int divisions,
    ValueChanged<double> onChanged,
  ) {
    final step = (max - min) / divisions;
    void nudge(double by) => onChanged((value + by).clamp(min, max));
    return Column(
      children: [
        Row(
          children: [
            Expanded(child: Text(label)),
            IconButton(
              tooltip: 'Lower $label',
              icon: const Icon(Icons.remove),
              onPressed: () => nudge(-step),
            ),
            Text(text, style: NebulaStyles.numeric.copyWith(fontSize: 18)),
            IconButton(
              tooltip: 'Raise $label',
              icon: const Icon(Icons.add),
              onPressed: () => nudge(step),
            ),
          ],
        ),
        Slider(
          value: value,
          min: min,
          max: max,
          divisions: divisions,
          onChanged: onChanged,
        ),
      ],
    );
  }
}

class _TextDialog extends StatefulWidget {
  const _TextDialog({
    required this.title,
    required this.initial,
    required this.lines,
  });

  final String title;
  final String initial;
  final int lines;

  @override
  State<_TextDialog> createState() => _TextDialogState();
}

class _TextDialogState extends State<_TextDialog> {
  late final _text = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.title),
        content: TextField(
          controller: _text,
          autofocus: true,
          minLines: 1,
          maxLines: widget.lines,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(_text.text),
            child: const Text('Done'),
          ),
        ],
      );
}
